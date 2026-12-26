# Dishes go to Supabase when DATABASE_URL is set, otherwise to memory
import os
import time
import uuid
from collections import defaultdict, deque

from psycopg_pool import ConnectionPool

from .models import Dish, FeedbackRequest, Flag, ImageResult, ScanResponse

pool = None
if url := os.getenv("DATABASE_URL"):
    pool = ConnectionPool(url, min_size=1, max_size=5, check=ConnectionPool.check_connection,
                          kwargs={"prepare_threshold": None}, open=False)
    pool.open(wait=True)  # fail at startup if the connection string is wrong

IMAGE_RETRY_AFTER = 3600  # a failed picture is tried again after an hour
IMAGE_STALE_AFTER = 300  # a job that never finished (server restart) is started again

LIMITS = {"scan": (20, 3600), "image": (600, 3600), "feedback": (30, 3600)}  # (requests, seconds)

dishes: dict[tuple[str, str], Dish] = {}  # (dish_id, language of the text)
dish_ids: set[str] = set()
scans: dict[tuple[str, str], ScanResponse] = {}
images: dict[str, dict] = {}  # dish_id -> {status, source, url, credit, at}
feedback: dict[tuple[str, str], str] = {}
hits: dict[tuple[str, str], deque] = defaultdict(deque)


def dish_id_for(key: str, language: str) -> str:
    # the language is part of the id, so "pain" in English and French are different dishes
    return uuid.uuid5(uuid.NAMESPACE_URL, f"{language}:{key}").hex


def find_dish(key: str, language: str, target: str) -> Dish | None:
    """language is what the menu name is written in, target is what the user reads."""
    if not pool:
        return dishes.get((dish_id_for(key, language), target))
    with pool.connection() as conn:
        ids = conn.execute("select dish_id from dish_aliases where normalized_name = %s and language = %s",
                           (key, language)).fetchall()
        if len(ids) != 1:
            return None  # unknown or ambiguous names count as a miss
        dish_id = ids[0][0]
        text = conn.execute("select name, description, ingredients from dish_texts "
                            "where dish_id = %s and language = %s", (dish_id, target)).fetchone()
        if not text:
            return None
        flags = conn.execute("select code, likelihood, source from dish_flags where dish_id = %s order by code",
                             (dish_id,)).fetchall()
        reviewed = conn.execute("select reviewed from dishes where id = %s", (dish_id,)).fetchone()[0]
        image = conn.execute("select url, source, author, license from dish_images where dish_id = %s and status = 'ready' "
                             "order by source desc limit 1", (dish_id,)).fetchone()  # library before ai
    credit = None
    if image and image[1] == "library":
        credit = ", ".join(part for part in (image[2], image[3]) if part) or None
    return Dish(dish_id=dish_id.hex, name=text[0], description=text[1], ingredients=text[2],
                flags=[Flag(code=c, likelihood=l, source=s) for c, l, s in flags], reviewed=reviewed,
                image_url=image[0] if image else None, image_is_ai=bool(image) and image[1] == "ai",
                image_credit=credit)


def save_dish(key: str, dish: Dish, language: str, target: str) -> Dish:
    """Saves the dish and returns what is stored, so the user sees what the next scan will show."""
    if not pool:
        dishes[(dish.dish_id, target)] = dish
        dish_ids.add(dish.dish_id)
        return dish
    with pool.connection() as conn:  # one transaction, so a dish is never half saved
        conn.execute("insert into dishes (id, canonical_name) values (%s, %s) on conflict do nothing",
                     (dish.dish_id, key))
        conn.execute("insert into dish_aliases values (%s, %s, %s) on conflict do nothing",
                     (dish.dish_id, key, language))
        conn.execute("insert into dish_texts values (%s, %s, %s, %s, %s) on conflict do nothing",
                     (dish.dish_id, target, dish.name, dish.description, dish.ingredients))
        for f in dish.flags:
            conn.execute("insert into dish_flags values (%s, %s, %s, %s) on conflict do nothing",
                         (dish.dish_id, f.code, f.likelihood, f.source))
    return find_dish(key, language, target) or dish


def has_dish(dish_id: str) -> bool:
    if not pool:
        return dish_id in dish_ids
    try:
        uuid.UUID(dish_id)
    except ValueError:
        return False
    with pool.connection() as conn:
        return conn.execute("select 1 from dishes where id = %s", (dish_id,)).fetchone() is not None


def _credit(author: str | None, license: str | None) -> str | None:
    return ", ".join(part for part in (author, license) if part) or None


def get_image(dish_id: str) -> ImageResult | None:
    """The best picture we have, or None when nobody should wait for one (never tried, or time to retry)."""
    now = time.time()
    if not pool:
        row = images.get(dish_id)
        if row and row["status"] != "ready":
            limit = IMAGE_STALE_AFTER if row["status"] == "pending" else IMAGE_RETRY_AFTER
            if now - row["at"] > limit:
                del images[dish_id]
                return None
        return row and ImageResult(status=row["status"], url=row["url"], is_ai=row["source"] == "ai", credit=row["credit"])
    with pool.connection() as conn:
        # a ready picture first, library before ai
        row = conn.execute("select status, source, url, author, license, extract(epoch from now() - created_at) "
                           "from dish_images where dish_id = %s order by (status = 'ready') desc, source desc limit 1",
                           (dish_id,)).fetchone()
        if not row:
            return None
        status, source, url, author, license, age = row
        if status != "ready" and age > (IMAGE_STALE_AFTER if status == "pending" else IMAGE_RETRY_AFTER):
            conn.execute("delete from dish_images where dish_id = %s and source = 'ai' and status = %s", (dish_id, status))
            return None
    credit = _credit(author, license) if source == "library" else None
    return ImageResult(status=status, url=url, is_ai=source == "ai", credit=credit)


def claim_image(dish_id: str) -> bool:
    """True for the one caller that should start the job, so a dish is never fetched twice at once."""
    if not pool:
        if dish_id in images:
            return False
        images[dish_id] = {"status": "pending", "source": "ai", "url": None, "credit": None, "at": time.time()}
        return True
    with pool.connection() as conn:  # the unique index one_ai_image_per_dish makes this safe
        row = conn.execute("insert into dish_images (dish_id, source, status) values (%s, 'ai', 'pending') "
                           "on conflict do nothing returning id", (dish_id,)).fetchone()
    return row is not None


def finish_image(dish_id: str, source: str, url: str, author: str | None = None, license: str | None = None,
                 source_page: str | None = None) -> None:
    if not pool:
        images[dish_id] = {"status": "ready", "source": source, "url": url, "credit": _credit(author, license) if source == "library" else None,
                           "at": time.time()}
        return
    with pool.connection() as conn:
        if source == "library":  # the photo replaces the waiting ai row
            conn.execute("insert into dish_images (dish_id, source, status, url, license, author, source_page) "
                         "values (%s, 'library', 'ready', %s, %s, %s, %s)", (dish_id, url, license, author, source_page))
            conn.execute("delete from dish_images where dish_id = %s and source = 'ai' and status = 'pending'", (dish_id,))
        else:
            conn.execute("update dish_images set status = 'ready', url = %s where dish_id = %s and source = 'ai'",
                         (url, dish_id))


def fail_image(dish_id: str) -> None:
    if not pool:
        images[dish_id] = {"status": "failed", "source": "ai", "url": None, "credit": None, "at": time.time()}
        return
    with pool.connection() as conn:
        conn.execute("update dish_images set status = 'failed', created_at = now() where dish_id = %s and source = 'ai'",
                     (dish_id,))


def image_subject(dish_id: str) -> tuple[list[str], str]:
    """Names to search for (English first, then the menu's own name) and the description for an AI picture."""
    if not pool:
        found = [d for (i, _), d in dishes.items() if i == dish_id]
        return ([found[0].name] if found else []), (found[0].description if found else "")
    with pool.connection() as conn:
        canonical = conn.execute("select canonical_name from dishes where id = %s", (dish_id,)).fetchone()
        text = conn.execute("select name, description from dish_texts where dish_id = %s "
                            "order by (language = 'en') desc limit 1", (dish_id,)).fetchone()
    names = [n for n in (text and text[0], canonical and canonical[0]) if n]
    return list(dict.fromkeys(names)), (text[1] if text else "")


def save_feedback(device_id: str, req: FeedbackRequest) -> str:
    if not pool:
        return feedback.setdefault((device_id, req.report_id), uuid.uuid4().hex)
    dish_id = req.dish_id if has_dish(req.dish_id or "") else None  # the dish may be gone, keep the report
    with pool.connection() as conn:
        row = conn.execute(
            "insert into feedback (report_id, device_id, dish_id, item_name, language, category, note) "
            "values (%s, %s, %s, %s, %s, %s, %s) on conflict (device_id, report_id) do nothing returning id",
            (req.report_id, device_id, dish_id, req.item_name, req.language, req.category, req.note)).fetchone()
        if not row:  # a retry of a report we already have
            row = conn.execute("select id from feedback where device_id = %s and report_id = %s",
                               (device_id, req.report_id)).fetchone()
    return row[0].hex


def allow(device_id: str, action: str) -> bool:
    limit, window = LIMITS[action]
    queue, now = hits[(device_id, action)], time.monotonic()
    while queue and now - queue[0] > window:
        queue.popleft()
    if len(queue) >= limit:
        return False
    queue.append(now)
    return True
