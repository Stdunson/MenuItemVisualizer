import base64
import secrets
from pathlib import Path

from fastapi import Depends, FastAPI, HTTPException, Request
from fastapi.responses import Response

from . import fake_gemini, store
from .auth import authorize
from .models import (Challenge, FeedbackReceipt, FeedbackRequest, ImageResult, Registration, ScanItem,
                     ScanRequest, ScanResponse)

app = FastAPI(title="Menu Visualizer")

PLACEHOLDER = base64.b64decode(
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mN88P/BfwAJhAPk1Ff7vQAAAABJRU5ErkJggg=="
)


def check_rate_limit(device_id: str, action: str) -> None:
    if not store.allow(device_id, action):
        raise HTTPException(429, "rate limit reached")


@app.get("/health")
def health() -> dict:
    return {"ok": True, "database": "supabase" if store.pool else "memory"}


@app.post("/v1/scans")
def handle_scan(req: ScanRequest, device_id: str = Depends(authorize)) -> ScanResponse:
    if (device_id, req.scan_id) in store.scans:
        return store.scans[(device_id, req.scan_id)]  # a retry costs nothing
    check_rate_limit(device_id, "scan")
    menu_items, unread = fake_gemini.parse_menu(req.lines)
    results = []
    for item in menu_items:
        key = fake_gemini.normalize_name(item.original_name)
        dish = store.find_dish(key, "en")  # fake text is English only for now
        if not dish and (dish := fake_gemini.enrich_dish(key, store.dish_id_for(key))):
            store.save_dish(key, dish, "en")
        results.append(ScanItem(item=item, dish=dish, status="ok" if dish else "info_unavailable"))
    response = ScanResponse(scan_id=req.scan_id, items=results, unread_line_ids=unread,
                            menu_title=fake_gemini.menu_title(req.lines))
    store.scans[(device_id, req.scan_id)] = response
    return response


@app.get("/v1/dishes/{dish_id}/image")
def handle_image(dish_id: str, request: Request, device_id: str = Depends(authorize)) -> ImageResult:
    if not store.has_dish(dish_id):
        raise HTTPException(404, "unknown dish")
    check_rate_limit(device_id, "image")
    if dish_id not in store.image_requests:
        store.image_requests.add(dish_id)
        return ImageResult(status="pending")  # first call is pending so the app can test polling
    url = str(request.url_for("placeholder"))
    return ImageResult(status="ready", url=url, is_ai=True)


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
