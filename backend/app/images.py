# Dish pictures: a free photo from Wikimedia Commons first, an AI picture only when there is none
import html
import io
import logging
import os
import re
from dataclasses import dataclass

import httpx
from PIL import Image

from . import store

log = logging.getLogger("menu.images")

COMMONS_API = "https://commons.wikimedia.org/w/api.php"
USER_AGENT = "MenuLens/0.1 (https://github.com/Stdunson/MenuItemVisualizer)"  # Wikimedia asks for a real contact
BUCKET = "dish-images"
MAX_SIDE = 800  # pixels, the phone never shows a dish larger than this
MAX_DOWNLOAD = 10_000_000  # bytes
CANDIDATES = 3  # photos tried per dish before giving up on Commons
IMAGE_MODEL = os.getenv("GEMINI_IMAGE_MODEL", "gemini-2.5-flash-image")
OK_MIME = {"image/jpeg", "image/png", "image/webp"}
Image.MAX_IMAGE_PIXELS = 40_000_000


@dataclass
class Photo:
    url: str  # a ready-made 800 px copy on upload.wikimedia.org
    author: str
    license: str
    page: str


def mode() -> str:
    return "supabase" if os.getenv("SUPABASE_URL") and os.getenv("SUPABASE_SECRET_KEY") else "fake"


def new_client() -> httpx.Client:
    return httpx.Client(timeout=20, headers={"User-Agent": USER_AGENT}, follow_redirects=True)


def _text(value: str) -> str:
    return " ".join(html.unescape(re.sub(r"<[^>]+>", " ", value or "")).split())  # Commons authors come as HTML


def _free(license: str, meta: dict) -> bool:
    if meta.get("NonFree", {}).get("value") or meta.get("Restrictions", {}).get("value"):
        return False
    lic = license.lower()
    if re.search(r"\b(nc|nd)\b|non-?commercial|no-?deriv", lic):
        return False  # we shrink the picture and the app is free to ship in any case, so keep it simple
    return lic.startswith(("cc", "public domain", "pd", "attribution"))


def find_photos(client: httpx.Client, name: str) -> list[Photo]:
    """Free photos whose file name shares a word with the dish, best search match first."""
    words = {w for w in re.findall(r"\w+", name.lower()) if len(w) >= 3}
    if not words:
        return []
    reply = client.get(COMMONS_API, params={
        "action": "query", "format": "json", "formatversion": 2, "generator": "search", "gsrsearch": name,
        "gsrnamespace": 6, "gsrlimit": 10, "prop": "imageinfo", "iiprop": "url|mime|extmetadata",
        "iiurlwidth": MAX_SIDE, "iiextmetadatafilter": "Artist|LicenseShortName|NonFree|Restrictions"})
    reply.raise_for_status()
    pages = sorted(reply.json().get("query", {}).get("pages", []), key=lambda p: p.get("index", 0))
    found = []
    for page in pages:
        info = (page.get("imageinfo") or [{}])[0]
        meta = info.get("extmetadata", {})
        license = _text(meta.get("LicenseShortName", {}).get("value", ""))
        title = page.get("title", "").lower()
        if (info.get("mime") in OK_MIME and info.get("thumburl") and license and _free(license, meta)
                and words & set(re.findall(r"\w+", title))):
            author = _text(meta.get("Artist", {}).get("value", "")) or "Wikimedia Commons"
            found.append(Photo(info["thumburl"], author[:120], license[:60], info.get("descriptionurl", "")))
    return found


def download(client: httpx.Client, url: str) -> bytes:
    reply = client.get(url)
    reply.raise_for_status()
    if len(reply.content) > MAX_DOWNLOAD:
        raise ValueError("picture is too large")
    return reply.content


def shrink(data: bytes) -> bytes:
    image = Image.open(io.BytesIO(data))
    image.load()
    image = image.convert("RGB")  # drops transparency, so every picture can be a JPEG
    image.thumbnail((MAX_SIDE, MAX_SIDE))
    out = io.BytesIO()
    image.save(out, "JPEG", quality=82, optimize=True)
    return out.getvalue()


def upload(client: httpx.Client, path: str, data: bytes) -> str:
    """Saves to the public Supabase bucket and returns the public address."""
    base = os.environ["SUPABASE_URL"].rstrip("/")
    reply = client.post(f"{base}/storage/v1/object/{BUCKET}/{path}", content=data, headers={
        "apikey": os.environ["SUPABASE_SECRET_KEY"],  # the key goes in apikey only, not in Authorization
        "Content-Type": "image/jpeg", "x-upsert": "true"})
    reply.raise_for_status()
    return f"{base}/storage/v1/object/public/{BUCKET}/{path}"


def generate_ai(name: str, description: str) -> bytes:
    from . import gemini  # imported here so the photo path works without the AI library set up
    prompt = (f"A realistic photo of the dish '{name}' served on a plate in a restaurant, natural light, "
              f"seen from slightly above. {description} No text, no people, no logos.")
    response = gemini._get_client().models.generate_content(model=IMAGE_MODEL, contents=[prompt])
    for part in response.parts or []:
        if part.inline_data and part.inline_data.data:
            return part.inline_data.data
    raise ValueError("the model returned no picture")


def run(dish_id: str, placeholder_url: str = "") -> None:
    """Background job: finds the picture for a dish the caller has already claimed."""
    try:
        if mode() == "fake":
            store.finish_image(dish_id, "ai", placeholder_url)
            return
        names, description = store.image_subject(dish_id)
        with new_client() as client:
            for name in names:
                try:
                    for photo in find_photos(client, name)[:CANDIDATES]:
                        try:
                            data = shrink(download(client, photo.url))
                        except Exception as err:  # one bad file should not stop the others
                            log.warning("skipping photo %s: %s", photo.page, err)
                            continue
                        url = upload(client, f"library/{dish_id}.jpg", data)
                        store.finish_image(dish_id, "library", url, photo.author, photo.license, photo.page)
                        return
                except Exception as err:  # Commons is down or slow, fall back to the next name or an AI picture
                    log.warning("commons search failed for %r: %s", name, err)
            if not names:
                raise ValueError("dish has no name")
            data = shrink(generate_ai(names[0], description))
            url = upload(client, f"ai/{dish_id}.jpg", data)
        store.finish_image(dish_id, "ai", url)
    except Exception as err:
        log.error("no picture for dish %s: %s", dish_id, err)
        store.fail_image(dish_id)
