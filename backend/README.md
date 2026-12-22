# Menu Visualizer server (starter)

Gemini is faked. Set `DATABASE_URL` to save dishes in Supabase; without it, data resets on restart.

## Run

    pip install -r requirements.txt
    DEV_AUTH_TOKEN=pick-something uvicorn app.main:app --reload

Open http://localhost:8000/docs to see and try every endpoint.

## For the app developer

Send the header `X-Dev-Token: <your DEV_AUTH_TOKEN>` until App Attest is added.

    POST /v1/scans
    {"scan_id": "abc", "target_language": "en",
     "lines": [{"id": 0, "text": "Pad Thai $12.50", "confidence": 0.95, "box": [0, 0, 1, 1]}]}

Sample dishes: Pad Thai, Margherita Pizza, Tonkotsu Ramen. Anything else returns `info_unavailable`.

`menu_title` is always "Sample Bistro" so the app can test editing it.

Send a report with `POST /v1/feedback`: `report_id` (a UUID you make, so retries are safe), `category` (`translation`, `ai_image`, `description` or `allergen`), optional `dish_id`, `item_name` and `note` (500 characters at most), and `language`. It returns 201 and `{"id": ...}`, and the same `report_id` returns the same id.

The first image request returns `pending`, and the next returns a one-pixel placeholder.

## Deploy on Railway

Deploy this folder, then set `DEV_AUTH_TOKEN` in the service variables. Remove it before public release.

## Database

Run `schema.sql` once in the Supabase SQL Editor. Before connecting real Gemini, clear the sample dishes with `delete from dishes;`. Reports in `feedback` are kept.

If you ran `schema.sql` before the feedback table existed, run `migrations/002_feedback.sql` once instead of running `schema.sql` again.
