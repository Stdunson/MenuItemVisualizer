# 03 — Local FastAPI Backend Spec

## 1. Purpose & Constraints
- **Local-only prototype** built with Python 3.11+ and FastAPI.
- **No user login or auth required** for MVP.
- Protects third-party API keys via `.env` and provides a clean REST contract so the backend can later be deployed to cloud/serverless without changing iOS client logic.
- Includes a local **SQLite + disk cache** (`./cache/`) for normalized dish names -> stock/AI images and parsed dish metadata to minimize latency and API costs.

## 2. Endpoints

### `GET /v1/health`
Returns `200 OK` with `{"status": "ok"}`.

### `POST /v1/menus/parse`
Parses raw OCR text from a menu into structured sections, translations, allergen flags, and stock/cached image URLs.

**Request (`application/json`):**
```json
{
  "ocr_text": "string (raw Vision OCR text)",
  "target_language": "en",
  "target_currency": "USD",
  "source_currency_override": null,
  "user_flags": ["peanut", "pork", "dairy"]
}
```

**Response (`200 OK`):**
```json
{
  "detected_language": "fr",
  "detected_currency": "EUR",
  "disclaimer": "Allergen and dietary warnings are estimates only. Always confirm ingredients with restaurant staff.",
  "sections": [
    {
      "title": "Main Courses",
      "original_title": "Plats Principaux",
      "items": [
        {
          "id": "uuid-or-hash",
          "original_name": "Pâtes Carbonara",
          "translated_name": "Pasta Carbonara",
          "normalized_english_name": "pasta carbonara",
          "image_search_query": "pasta carbonara",
          "description": "Pasta with egg, hard cheese, black pepper, and cured pork.",
          "price_text": "16€",
          "price_amount": 16.0,
          "price_currency_code": "EUR",
          "converted_price_text": "~$17.40",
          "commonly_contains": ["wheat_gluten", "dairy", "egg", "pork"],
          "may_contain": [],
          "uncertainty_note": null,
          "image_status": "ready",
          "image_source": "stock",
          "image_url": "http://127.0.0.1:8000/v1/cache/images/pasta_carbonara.jpg"
        }
      ]
    }
  ]
}
```

### `POST /v1/dishes/image`
On-demand image lookup or AI generation for a single dish (used when `image_status == "needs_generation"`).

**Request:**
```json
{
  "image_search_query": "ndole cameroonian bitterleaf peanut stew",
  "normalized_english_name": "ndole",
  "original_name": "Ndolé",
  "description": "Cameroonian stew of bitterleaf, groundnuts (peanuts), and meat or fish."
}
```

**Response (`200 OK`):**
```json
{
  "image_status": "ready",
  "image_source": "ai_generated",
  "image_url": "http://127.0.0.1:8000/v1/cache/images/ndole_ai.png"
}
```

### `GET /v1/cache/images/{filename}`
Serves cached stock or AI-generated images from local disk.

## 3. Backend Processing Pipelines

### Menu Parsing, Translation & Currency Conversion
- Uses a fast cloud LLM (e.g., Gemini API via `google-genai`) with **Structured Outputs (JSON Schema)** enforcing the exact `DietaryFlag` enum values (see `04-allergens-and-safety.md`).
- System prompt rules:
  1. Group items into logical menu sections; ignore non-food clutter (addresses, Wi-Fi passwords, page numbers).
  2. Auto-detect source language; translate dish name and write a concise 1-sentence description in `target_language`.
  3. Generate a clean, descriptive `image_search_query` in English that captures the actual food visually—even for **generic/rotating titles with ingredients** (e.g., `"Daily Soup: Roasted tomato, basil, cream"` → `"roasted tomato basil cream soup with croutons"`) and **branded/creative restaurant titles** (e.g., `"Cowboy Ribeye"` → `"bone-in grilled ribeye steak"`).
  4. Infer `commonly_contains` (ingredients standard to the dish or explicitly listed in its menu description) and `may_contain` (common regional variations, hidden bases like stock/sauce, or ambiguous ingredients).
  5. Never mark a dish as "safe" or "allergen-free." If a dish has a generic title **and no ingredient description** (e.g., `"Soup of the Day"` with no details), set `uncertainty_note` to `"Dish ingredients vary; ask staff."`
  6. **Price & Currency:** Extract `price_text`, `price_amount`, and `price_currency_code` only when unambiguous (never guess `$` without `source_currency_override` or clear context). FastAPI fetches and caches daily exchange rates (e.g., Frankfurter/ECB) in SQLite to compute `converted_price_text` (e.g., `"~$17.40"`). If rates are unavailable or currency is ambiguous, omit `converted_price_text` gracefully.

### Image Retrieval Pipeline (Stock-First -> AI Fallback)
1. **Local Cache Check:** Normalize `image_search_query` (lowercase, trimmed, hashed if long) as the cache key—so generic titles with different ingredients (e.g., `"Daily Soup: Tomato"` vs `"Daily Soup: Broccoli Cheddar"`) never collide. If cached on disk, return immediately (`image_status: "ready"`).
2. **Stock Photo Lookup:** Query a stock/food photo API (e.g., Unsplash, Pexels, or Wikimedia Commons) using `image_search_query`. Validate relevance; if a match is found, download & cache locally, and return `image_source: "stock"`.
3. **On-Demand AI Generation:** During `/v1/menus/parse`, do **not** run AI image generation (to keep menu scan fast). Instead return `image_status: "needs_generation"`. Only when the client calls `/v1/dishes/image`, generate a realistic food photo using `image_search_query` + `description`, cache it to disk, and return `image_source: "ai_generated"`.

## 4. Environment Configuration (`.env`)
- `LLM_API_KEY` — API key for menu parsing/translation LLM
- `IMAGE_GEN_API_KEY` — API key for fallback AI image generation (can share `LLM_API_KEY` if using Gemini)
- `STOCK_PHOTO_API_KEY` — API key for Unsplash/Pexels
- `CACHE_DIR` — Path to local image/SQLite cache (default `./cache`)
