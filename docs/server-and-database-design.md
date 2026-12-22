# Menu Visualizer: server and database design

Dec 14, 2026. Author: Chris

## Scope and request flow

The server turns OCR lines from the phone into a list of dishes with descriptions, possible allergens and images. Diet settings and scan history stay on the phone, so the database holds only dish data.

This design assumes Python (FastAPI) and PostgreSQL, which are proposals rather than settled choices. The models will most likely be Gemini. The server will run on Railway, with Supabase for the database and image storage.

1. The phone sends OCR lines, plus image crops of any low-confidence lines.
2. The text model splits the lines into menu items and reads any ingredients printed on the menu.
3. The server looks up all the item names in the database in one batch.
4. The text model describes only the dishes that were not found, and the server saves them.
5. The server returns every item. The phone compares the warnings with the user's diet settings.
6. Saved image links come with the results. The phone requests a missing image when its item scrolls into view.

Step 2 is a model call on every scan, not only on a database miss. Names must be split out of the raw lines before they can be matched.

## API contract with the mobile app

The app needs three main endpoints and two for App Attest setup, and both developers should agree on them before building.

| Endpoint | Input | Output |
| --- | --- | --- |
| POST /v1/scans | ScanRequest | ScanResponse |
| GET /v1/dishes/{dish\_id}/image | dish\_id | ImageResult: ready, pending or failed |
| GET /v1/attest/challenge | none | One-time challenge |
| POST /v1/attest/register | key\_id, attestation, challenge | Success or rejection |
| POST /v1/feedback | FeedbackRequest | FeedbackReceipt, status 201 |

No login is needed. The app registers once with App Attest, then signs each scan and image request. Rate limits are counted per attested key. A pending image means the phone should ask again after a few seconds. A request over the rate limit gets error 429.

## Server data models

Warnings from the printed menu are kept apart from warnings about the dish in general, because each restaurant cooks differently.

Request models:

```python
class OCRLine:
    id: int
    text: str
    confidence: float          # 0 to 1, from Apple OCR
    box: tuple[float, float, float, float]  # x, y, width, height, used to group lines

class LineCrop:
    line_id: int
    jpeg_base64: str           # sent only for low-confidence lines

class ScanRequest:
    scan_id: str               # made by the phone, so retries are safe
    lines: list[OCRLine]
    crops: list[LineCrop]
    target_language: str       # for example "en" or "fr"
```

Internal and response models:

```python
class Flag:
    code: str                  # "peanut", "gluten", "meat", "gelatin", "honey"
    likelihood: str            # "listed", "common" or "possible"
    source: str                # "menu", "reviewed" or "ai"

class MenuItem:
    line_ids: list[int]
    original_name: str
    translated_name: str
    source_language: str
    price_text: str | None
    menu_flags: list[Flag]     # from ingredients printed on this menu

class Dish:
    dish_id: str
    name: str
    description: str           # in the target language
    ingredients: list[str]
    flags: list[Flag]
    reviewed: bool             # False until a person checks it
    image_url: str | None      # filled when an image already exists
    image_is_ai: bool          # the app labels AI images
    image_credit: str | None   # author and license, shown with Commons photos

class ScanItem:
    item: MenuItem
    dish: Dish | None
    status: str                # "ok" or "info_unavailable"

class ScanResponse:
    scan_id: str
    items: list[ScanItem]
    unread_line_ids: list[int] # lines the server could not parse
    menu_title: str | None     # restaurant name from the menu header; the user can edit it

class ImageResult:
    status: str                # "ready", "pending" or "failed"
    url: str | None
    is_ai: bool                # the app labels AI images
    credit: str | None         # author and license for Commons photos

class FeedbackRequest:
    report_id: str             # made by the phone, so retries are safe
    category: str              # "translation", "ai_image", "description" or "allergen"
    dish_id: str | None        # missing when the item had no dish
    item_name: str | None      # the menu name, for items with no dish
    language: str              # the language the user read the result in
    note: str | None           # optional, 500 characters at most

class FeedbackReceipt:
    id: str
```

## Key server functions

Two handlers call everything else, one for scans and one for images.

```python
# handlers
def handle_scan(req: ScanRequest, token: str) -> ScanResponse
def handle_image(dish_id: str, token: str) -> ImageResult
def handle_feedback(req: FeedbackRequest, token: str) -> FeedbackReceipt

# access
def create_challenge() -> str                         # single use, expires quickly
def register_device(key_id: str, attestation: bytes, challenge: str) -> None
def authorize(key_id: str, assertion: bytes, body: bytes) -> str  # verifies signature and counter
def check_rate_limit(device_id: str, action: str) -> None

# menu reading
def parse_menu(lines: list[OCRLine], crops: list[LineCrop], target_language: str) -> tuple[list[MenuItem], str | None, list[int]]  # items, menu title, unread lines
def normalize_name(name: str) -> str                  # lowercase, trim, drop prices and punctuation

# dish data
def match_dishes(keys: list[tuple[str, str]], target_language: str) -> dict[tuple[str, str], Dish]  # key = (name, language)
def translate_dishes(dish_ids: list[str], target_language: str) -> list[Dish]  # found, but not in this language
def enrich_dishes(items: list[MenuItem], target_language: str) -> list[Dish]  # one batched call for misses
def save_dishes(dishes: list[Dish], aliases: list[tuple[str, str]]) -> list[Dish]  # aliases in same order
def build_response(scan_id: str, items: list[MenuItem], dishes: dict, menu_title: str | None, unread: list[int]) -> ScanResponse

# images
def find_image(dish_id: str) -> ImageResult | None    # database, then photo library
def generate_image(dish_id: str) -> ImageResult       # runs in the background

# feedback
def save_feedback(device_id: str, req: FeedbackRequest) -> str  # a repeated report_id returns the first id
```

`match_dishes` uses exact matches on saved aliases only. A fuzzy match could attach the wrong dish, and so the wrong allergens. If one name points to two dishes, treat it as a miss.

`parse_menu` and `enrich_dishes` must check the model's JSON against the models above. Retry once, then return the item as `info_unavailable`.

## Database tables

Five tables cover dish data, one holds attested devices and one holds user reports, with names and descriptions split out so one dish can serve many languages. The SQL is in `backend/schema.sql`.

| Table | Columns | Rules |
| --- | --- | --- |
| dishes | id, canonical\_name, reviewed, created\_at | One row per dish |
| dish\_aliases | dish\_id, normalized\_name, language | Indexed on (normalized\_name, language); unique with dish\_id |
| dish\_texts | dish\_id, language, name, description, ingredients | Unique on (dish\_id, language) |
| dish\_flags | dish\_id, code, likelihood, source | Unique on (dish\_id, code) |
| dish\_images | id, dish\_id, source, status, url, license, author, source\_page, created\_at | One AI image per dish |
| devices | key\_id, public\_key, sign\_count, created\_at | One row per app install |
| feedback | id, report\_id, device\_id, dish\_id, item\_name, language, category, note, status, created\_at | Unique on (device\_id, report\_id); status is new, reviewed, fixed or dismissed |

A single images table with a `source` column (library or AI) replaces a separate table for AI images. The unique AI row also stops two users from generating the same image at once.

## Safety rules and open questions

The server only ever warns, and never says a dish is safe.

- An empty flag list means unknown, so the app always asks the user to confirm with staff.
- Menu warnings are added to dish warnings and never remove one.
- AI-written dish data will mostly go unreviewed, so the app labels it as AI and automated tests check it.
- Menu photo crops are used for the request and then discarded.

## User reports

The app saves each Flag Issue report on the phone and sends it to POST /v1/feedback with a `report_id`, so a retry never creates a duplicate. The server stores every report in the `feedback` table and does not change any dish automatically. A report about a dish the server no longer has is still accepted, because the app may have saved the menu before the dish was removed. Read allergen reports first, since a missing warning is the most serious mistake. Each device can send 30 reports an hour.

## Diet warnings

The server flags ingredients, and the phone matches them to the user's diet. The app never labels a dish vegan, vegetarian or gluten free.

| Diet setting | Warns on these codes |
| --- | --- |
| Vegetarian | meat, pork, beef, fish, crustaceans, molluscs, gelatin |
| Vegan | all vegetarian codes, plus milk, egg, honey |
| Gluten free | gluten |

## Warning codes

The server and the app must use exactly these codes, so a flag from the server always matches a setting in the app.

| Group | Codes | Note |
| --- | --- | --- |
| Allergens | milk, egg, peanut, tree\_nuts, gluten, soy, fish, crustaceans, molluscs, sesame, mustard, sulfites, celery, lupin | The 14 EU allergens |
| Dietary and religious | pork, beef, meat, alcohol, gelatin, honey | meat means any meat or poultry, so a pork dish carries both pork and meat |

The app's Shellfish chip turns on both crustaceans and molluscs, and the badge names the specific one found. Vegetarian, vegan and gluten free are presets in the app that turn on the codes in the diet table above. The server never sends them. Once the app ships, a code is never renamed, only added.

## Testing the AI output

A fixed test set of about 100 dishes with known ingredients checks the AI before release. Run it again after any model or prompt change.

The main measure is missed warnings, since a miss is worse than a false alarm. The set should include menu photos, foreign-language names and dishes with hidden ingredients, such as fish sauce.

## Open decisions

- [x] Shavaughn's confirmation of the warning codes above, including how the Shellfish chip maps to crustaceans and molluscs.
- [ ] Which Gemini text and image models to use, and the monthly cost limit.
- [ ] How to load Wikipedia and Wikimedia Commons images, keeping each image's license and author.
- [ ] What miss rate on the test set is acceptable for release.
- [ ] How the app signs each request for App Attest: the header names and what is signed. A starting proposal is X-Key-Id and X-Assertion, signing a hash of the method, path and body.
