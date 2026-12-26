import base64
import secrets
from pathlib import Path

from fastapi import BackgroundTasks, Depends, FastAPI, HTTPException, Request
from fastapi.responses import Response

from . import ai, images, store
from .auth import authorize
from .models import (Challenge, Entry, FeedbackReceipt, FeedbackRequest, ImageResult, Registration,
                     ScanItem, ScanRequest, ScanResponse)
from .names import normalize_name

app = FastAPI(title="Menu Visualizer")

MAX_NEW_DISHES = 80  # most unknown dishes we describe in one scan, to cap the cost

PLACEHOLDER = base64.b64decode(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mN88P/BfwAJhAPk1Ff7vQAAAABJRU5ErkJggg=="
)


def check_rate_limit(device_id: str, action: str) -> None:
    if not store.allow(device_id, action):
        raise HTTPException(429, "rate limit reached")


@app.get("/health")
def health() -> dict:
    return {"ok": True, "database": "supabase" if store.pool else "memory", "ai": ai.mode(), "images": images.mode()}


@app.post("/v1/scans")
def handle_scan(req: ScanRequest, device_id: str = Depends(authorize)) -> ScanResponse:
    if (device_id, req.scan_id) in store.scans:
        return store.scans[(device_id, req.scan_id)]  # a retry costs nothing
    check_rate_limit(device_id, "scan")
    target = req.target_language
    try:
        menu_items, menu_title, unread = ai.parse_menu(req.lines, req.crops, target)
    except ai.AIError:
        raise HTTPException(502, "could not read this menu, please try again")  # nothing is cached, a retry runs again
    slots, misses = [], {}
    for item in menu_items:
        key, language = normalize_name(item.original_name), item.source_language
        dish = store.find_dish(key, language, target) if key else None
        if key and not dish and (key, language) not in misses and len(misses) < MAX_NEW_DISHES:
            misses[(key, language)] = Entry(key, language, item, store.dish_id_for(key, language))
        slots.append((key, language, dish))
    described = ai.describe_new_dishes(list(misses.values()), target) if misses else {}
    for (key, language), dish in described.items():
        if dish:
            described[(key, language)] = store.save_dish(key, dish, language, target)
    results = []
    for item, (key, language, dish) in zip(menu_items, slots):
        dish = dish or described.get((key, language))
        results.append(ScanItem(item=item, dish=dish, status="ok" if dish else "info_unavailable"))
    response = ScanResponse(scan_id=req.scan_id, items=results, unread_line_ids=unread, menu_title=menu_title)
    store.scans[(device_id, req.scan_id)] = response
    return response


@app.get("/v1/dishes/{dish_id}/image")
def handle_image(dish_id: str, request: Request, background: BackgroundTasks,
                 device_id: str = Depends(authorize)) -> ImageResult:
    if not store.has_dish(dish_id):
        raise HTTPException(404, "unknown dish")
    check_rate_limit(device_id, "image")
    if found := store.get_image(dish_id):
        return found
    if store.claim_image(dish_id):  # only the first request starts the search, the app polls until it is ready
        background.add_task(images.run, dish_id, str(request.url_for("placeholder")))
    return ImageResult(status="pending")


@app.post("/v1/feedback", status_code=201)
def handle_feedback(req: FeedbackRequest, device_id: str = Depends(authorize)) -> FeedbackReceipt:
    check_rate_limit(device_id, "feedback")
    return FeedbackReceipt(id=store.save_feedback(device_id, req))


@app.get("/placeholder.png", name="placeholder")
def placeholder() -> Response:
    return Response(PLACEHOLDER, media_type="image/png")


@app.get("/v1/attest/challenge")
def create_challenge() -> Challenge:
    return Challenge(challenge=secrets.token_urlsafe(32))


@app.post("/v1/attest/register")
def register_device(body: Registration) -> None:
    raise HTTPException(501, "App Attest is not implemented yet")
