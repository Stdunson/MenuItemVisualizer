import io
import os
from types import SimpleNamespace

import httpx
import pytest
from PIL import Image

os.environ.setdefault("DEV_AUTH_TOKEN", "test-token")

from fastapi.testclient import TestClient  # noqa: E402

from app import images, store  # noqa: E402
from app.main import app  # noqa: E402

client = TestClient(app)
AUTH = {"X-Dev-Token": "test-token"}


def jpeg(size=(1600, 900), mode="RGB", fmt="JPEG"):
    out = io.BytesIO()
    Image.new(mode, size, "red").save(out, fmt)
    return out.getvalue()


def page(title, index, license="CC BY-SA 4.0", mime="image/jpeg", artist='<a href="x">Jane &amp; Co</a>', **extra):
    meta = {"LicenseShortName": {"value": license}, "Artist": {"value": artist}, **extra}
    return {"title": title, "index": index, "imageinfo": [{
        "thumburl": f"https://upload.wikimedia.org/{index}.jpg", "mime": mime,
        "descriptionurl": f"https://commons.wikimedia.org/wiki/{title}", "extmetadata": meta}]}


class Net:
    """A fake internet: Commons, the photo files and Supabase Storage."""

    def __init__(self, pages=(), fail_search=False):
        self.pages, self.fail_search, self.uploads, self.searches = list(pages), fail_search, [], 0

    def handler(self, request: httpx.Request) -> httpx.Response:
        if request.url.host == "commons.wikimedia.org":
            self.searches += 1
            if self.fail_search:
                return httpx.Response(503)
            return httpx.Response(200, json={"query": {"pages": self.pages}} if self.pages else {"batchcomplete": True})
        if request.url.host == "upload.wikimedia.org":
            return httpx.Response(200, content=jpeg())
        if request.url.host == "proj.supabase.co":
            self.uploads.append(request)
            return httpx.Response(200, json={"Key": "ok"})
        return httpx.Response(404)

    def install(self, monkeypatch):
        monkeypatch.setenv("SUPABASE_URL", "https://proj.supabase.co")
        monkeypatch.setenv("SUPABASE_SECRET_KEY", "sb_secret_test")
        monkeypatch.setattr(images, "new_client", lambda: httpx.Client(transport=httpx.MockTransport(self.handler)))


def new_dish(name="Pad Thai"):
    """A dish with no picture yet, also when the database remembers one from an earlier run."""
    dish_id = _scan(name)
    store.images.pop(dish_id, None)
    if store.pool:
        with store.pool.connection() as conn:
            conn.execute("delete from dish_images where dish_id = %s", (dish_id,))
    return dish_id


def _scan(name):
    body = {"scan_id": os.urandom(4).hex(), "lines": [{"id": 0, "text": name, "confidence": 0.9, "box": [0, 0, 1, 1]}]}
    return client.post("/v1/scans", json=body, headers=AUTH).json()["items"][0]["dish"]["dish_id"]


def test_find_photos_keeps_only_free_relevant_images():
    net = Net([
        page("File:Pad Thai.jpg", 2),
        page("File:Pad thai nonfree.jpg", 3, **{"NonFree": {"value": "true"}}),
        page("File:Pad thai nc.jpg", 4, license="CC BY-NC 4.0"),
        page("File:Pad thai drawing.svg", 5, mime="image/svg+xml"),
        page("File:Bangkok street.jpg", 6),
        page("File:Pad Thai in Bangkok.jpg", 1, license="Public domain", artist=""),
    ])
    with httpx.Client(transport=httpx.MockTransport(net.handler)) as http:
        found = images.find_photos(http, "pad thai")
    assert [p.page.rsplit("/", 1)[-1] for p in found] == ["File:Pad Thai in Bangkok.jpg", "File:Pad Thai.jpg"]
    assert found[0].author == "Wikimedia Commons" and found[0].license == "Public domain"
    assert found[1].author == "Jane & Co"  # tags and entities removed


def test_shrink_makes_a_small_jpeg_even_from_transparent_png():
    small = Image.open(io.BytesIO(images.shrink(jpeg((3000, 1000), "RGBA", "PNG"))))
    assert small.format == "JPEG" and max(small.size) == images.MAX_SIDE


def test_photo_is_saved_with_credit(monkeypatch):
    net = Net([page("File:Pad Thai.jpg", 1)])
    net.install(monkeypatch)
    dish_id = new_dish()
    assert store.claim_image(dish_id) and not store.claim_image(dish_id)  # only one job per dish
    images.run(dish_id)
    got = store.get_image(dish_id)
    assert got.status == "ready" and not got.is_ai and got.credit == "Jane & Co, CC BY-SA 4.0"
    assert got.url == f"https://proj.supabase.co/storage/v1/object/public/dish-images/library/{dish_id}.jpg"
    upload = net.uploads[0]
    assert upload.headers["apikey"] == "sb_secret_test" and "authorization" not in upload.headers
    assert Image.open(io.BytesIO(upload.content)).size[0] <= images.MAX_SIDE


def test_ai_picture_when_no_photo_exists(monkeypatch):
    net = Net()
    net.install(monkeypatch)
    asked = []
    monkeypatch.setattr(images, "generate_ai", lambda name, description: asked.append(name) or jpeg((500, 500)))
    dish_id = new_dish()
    store.claim_image(dish_id)
    images.run(dish_id)
    got = store.get_image(dish_id)
    assert got.status == "ready" and got.is_ai and got.credit is None and asked
    assert net.uploads[0].url.path.endswith(f"ai/{dish_id}.jpg")


def test_commons_outage_falls_back_to_ai(monkeypatch):
    net = Net(fail_search=True)
    net.install(monkeypatch)
    monkeypatch.setattr(images, "generate_ai", lambda name, description: jpeg((500, 500)))
    dish_id = new_dish()
    store.claim_image(dish_id)
    images.run(dish_id)
    assert store.get_image(dish_id).is_ai


def test_failure_is_recorded_then_retried_later(monkeypatch):
    Net().install(monkeypatch)

    def broken(name, description):
        raise ValueError("no picture")

    monkeypatch.setattr(images, "generate_ai", broken)
    dish_id = new_dish()
    store.claim_image(dish_id)
    images.run(dish_id)
    assert store.get_image(dish_id).status == "failed"
    assert not store.claim_image(dish_id)  # no retry storm
    if not store.pool:
        store.images[dish_id]["at"] -= store.IMAGE_RETRY_AFTER + 1
        assert store.get_image(dish_id) is None and store.claim_image(dish_id)


def test_endpoint_starts_one_job_then_returns_the_picture(monkeypatch):
    net = Net([page("File:Pad Thai.jpg", 1)])
    net.install(monkeypatch)
    store.hits.clear()
    dish_id = new_dish()
    url = f"/v1/dishes/{dish_id}/image"
    assert client.get(url, headers=AUTH).json()["status"] == "pending"  # the test client has finished the job by now
    ready = client.get(url, headers=AUTH).json()
    assert ready["status"] == "ready" and ready["credit"] and net.searches == 1


def test_stale_pending_job_is_restarted():
    dish_id = new_dish()
    store.claim_image(dish_id)
    if not store.pool:
        store.images[dish_id]["at"] -= store.IMAGE_STALE_AFTER + 1
        assert store.get_image(dish_id) is None


def test_generate_ai_reads_the_picture_from_the_reply(monkeypatch):
    from app import gemini
    data = jpeg((10, 10))
    reply = SimpleNamespace(parts=[SimpleNamespace(inline_data=None, text="hi"),
                                   SimpleNamespace(inline_data=SimpleNamespace(data=data), text=None)])
    models = SimpleNamespace(generate_content=lambda model, contents: reply)
    monkeypatch.setattr(gemini, "_client", SimpleNamespace(models=models))
    assert images.generate_ai("Pad Thai", "noodles") == data
    models.generate_content = lambda model, contents: SimpleNamespace(parts=[])
    with pytest.raises(ValueError):
        images.generate_ai("Pad Thai", "noodles")


@pytest.mark.skipif(not store.pool, reason="needs DATABASE_URL")
def test_image_rows_in_postgres(monkeypatch):
    Net([page("File:Tonkotsu Ramen.jpg", 1)]).install(monkeypatch)
    dish_id = new_dish("Tonkotsu Ramen")
    with store.pool.connection() as conn:
        conn.execute("delete from dish_images where dish_id = %s", (dish_id,))
    assert store.get_image(dish_id) is None
    assert store.claim_image(dish_id) and not store.claim_image(dish_id)
    assert store.get_image(dish_id).status == "pending"
    images.run(dish_id)
    got = store.get_image(dish_id)
    assert got.status == "ready" and not got.is_ai and got.credit == "Jane & Co, CC BY-SA 4.0"
    with store.pool.connection() as conn:  # the waiting ai row was replaced by the photo
        assert conn.execute("select count(*) from dish_images where dish_id = %s", (dish_id,)).fetchone()[0] == 1
    assert store.find_dish("tonkotsu ramen", "en", "en").image_credit == got.credit
