# Dishes go to Supabase when DATABASE_URL is set, otherwise to memory
import os
import time
import uuid
from collections import defaultdict, deque

from psycopg_pool import ConnectionPool

from .models import Dish, FeedbackRequest, Flag, ScanResponse

pool = None
if url := os.getenv("DATABASE_URL"):
    pool = ConnectionPool(url, min_size=1, max_size=5, check=ConnectionPool.check_connection,
                          kwargs={"prepare_threshold": None}, open=False)
    pool.open(wait=True)  # fail at startup if the connection string is wrong

LIMITS = {"scan": (20, 3600), "image": (600, 3600), "feedback": (30, 3600)}  # (requests, seconds)

dishes: dict[tuple[str, str], Dish] = {}  # (dish_id, language of the text)
dish_ids: set[str] = set()
scans: dict[tuple[str, str], ScanResponse] = {}
image_requests: set[str] = set()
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
