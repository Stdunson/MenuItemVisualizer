import os

import pytest

os.environ["DEV_AUTH_TOKEN"] = "test-token"

from fastapi.testclient import TestClient

from app import store
from app.main import app

client = TestClient(app)
AUTH = {"X-Dev-Token": "test-token"}


def scan(scan_id, *texts):
    lines = [{"id": i, "text": t, "confidence": 0.9, "box": [0, i, 1, 1]} for i, t in enumerate(texts)]
    return client.post("/v1/scans", json={"scan_id": scan_id, "lines": lines}, headers=AUTH)


def test_scan_returns_dishes_and_flags():
    body = scan("a", "Pad Thai $12.50", "Mystery stew with peanuts", "$4.00").json()
    pad, mystery = body["items"]
    assert pad["item"]["price_text"] == "$12.50"
    assert {f["code"] for f in pad["dish"]["flags"]} == {"peanut", "egg", "fish"}
    assert mystery["status"] == "info_unavailable"
    assert [f["code"] for f in mystery["item"]["menu_flags"]] == ["peanut"]
    assert body["unread_line_ids"] == [2]
    assert body["menu_title"] == "Sample Bistro"


def clear_images(dish_id):
    store.images.pop(dish_id, None)
    if store.pool:  # the database remembers pictures from earlier runs
        with store.pool.connection() as conn:
            conn.execute("delete from dish_images where dish_id = %s", (dish_id,))


def test_image_is_pending_then_ready():
    dish_id = scan("b", "Margherita Pizza").json()["items"][0]["dish"]["dish_id"]
    clear_images(dish_id)
    url = f"/v1/dishes/{dish_id}/image"
    assert client.get(url, headers=AUTH).json()["status"] == "pending"
    ready = client.get(url, headers=AUTH).json()
    assert ready["status"] == "ready"
    assert client.get(ready["url"]).status_code == 200


def test_bad_token_is_rejected():
    assert client.get("/v1/dishes/x/image").status_code == 401
    assert client.get("/v1/dishes/x/image", headers={"X-Dev-Token": "no"}).status_code == 401


def test_rate_limit():
    store.hits.clear()
    codes = [scan(f"r{i}", "Pad Thai").status_code for i in range(21)]
    assert codes[-1] == 429 and set(codes[:-1]) == {200}


def report(report_id, **kw):
    body = {"report_id": report_id, "category": "allergen", "language": "en", **kw}
    return client.post("/v1/feedback", json=body, headers=AUTH)


def test_feedback_is_stored_once_per_report_id():
    store.hits.clear()
    dish_id = scan("f", "Pad Thai").json()["items"][0]["dish"]["dish_id"]
    first = report("r1", dish_id=dish_id, note="No fish listed")
    assert first.status_code == 201
    assert report("r1", dish_id=dish_id).json() == first.json()
    assert report("r2", dish_id=dish_id).json()["id"] != first.json()["id"]


def test_feedback_accepts_unknown_dish_and_rejects_bad_input():
    store.hits.clear()
    assert report("r3", dish_id="gone", item_name="Mystery stew").status_code == 201
    assert report("r4", category="spam").status_code == 422
    assert report("r5", note="x" * 501).status_code == 422
    assert client.post("/v1/feedback", json={"report_id": "r6", "category": "allergen"}).status_code == 401


def test_feedback_rate_limit():
    store.hits.clear()
    codes = [report(f"l{i}").status_code for i in range(31)]
    assert codes[-1] == 429 and set(codes[:-1]) == {201}


@pytest.mark.skipif(not store.pool, reason="needs DATABASE_URL")
def test_photo_credit_and_report_saved_in_postgres():
    store.hits.clear()
    dish_id = scan("pg", "Tonkotsu Ramen").json()["items"][0]["dish"]["dish_id"]
    clear_images(dish_id)
    with store.pool.connection() as conn:
        conn.execute("insert into dish_images (dish_id, source, status, url, license, author) "
                     "values (%s, 'library', 'ready', 'https://x/y.jpg', 'CC BY 4.0', 'Jane Doe')", (dish_id,))
    dish = store.find_dish("tonkotsu ramen", "en", "en")
    assert dish.image_credit == "Jane Doe, CC BY 4.0" and dish.image_is_ai is False
    first = report("pg1", dish_id=dish_id).json()["id"]
    assert report("pg1", dish_id=dish_id).json()["id"] == first
    with store.pool.connection() as conn:
        count, saved_dish = conn.execute("select count(*), min(dish_id::text) from feedback "
                                         "where report_id = 'pg1'").fetchone()
    assert count == 1 and saved_dish.replace("-", "") == dish_id
