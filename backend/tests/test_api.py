import os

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


def test_image_is_pending_then_ready():
    dish_id = scan("b", "Margherita Pizza").json()["items"][0]["dish"]["dish_id"]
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
