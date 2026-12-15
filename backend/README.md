# Menu Visualizer server (starter)

Gemini and the database are faked, and data resets on restart.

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

The first image request returns `pending`, and the next returns a one-pixel placeholder.

## Deploy on Railway

Deploy this folder, then set `DEV_AUTH_TOKEN` in the service variables. Remove it before public release.
