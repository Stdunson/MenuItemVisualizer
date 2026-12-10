# 06 — Implementation Plan (Vertical Slices)

> **Rule for All Agents:** Read [state.md](../state.md) **first** before starting any ticket.  
> **Strict Separation:** Backend and iOS Frontend tasks are never mixed in the same ticket.  
> **Frontend Rule:** Every `[iOS]` ticket must reference the images in `Design Inspiration/` (`Inspo1.jpg`, `Inspo2.jpg`, `Inspo3.jpg`, `Inspo 4.avif`) and strictly follow [05-accessibility-and-ui.md](./05-accessibility-and-ui.md).

---

## Starting Scaffolding Tickets

### T-01 `[Backend]` FastAPI Project Scaffolding & Clean Structure
- **Blockers:** None
- **Specs to Read:** `Specs/00-index.md`, `Specs/03-backend-api.md`
- **Scope:**
  - Create `backend/` with clean modular architecture:
    - `backend/app/main.py` (FastAPI app factory, CORS for local dev)
    - `backend/app/core/config.py` (Pydantic `BaseSettings` loading `.env`)
    - `backend/app/core/database.py` (SQLite connection & table initialization in `./cache/app.db` + `./cache/images/`)
    - `backend/app/models/schemas.py` (Pydantic v2 DTOs + `DietaryFlag` enum)
    - `backend/app/api/v1/routes.py` (`GET /v1/health`)
    - `backend/app/services/` (empty service modules/interfaces for LLM, currency, images)
    - `backend/tests/test_health.py`
  - Add `backend/requirements.txt` (or `pyproject.toml`) and `backend/.env.example`.
- **Acceptance Criteria:**
  1. `uvicorn app.main:app --reload` starts cleanly from `backend/`.
  2. `GET /v1/health` returns `200 OK` with `{"status": "ok"}`.
  3. SQLite database and `./cache/images/` directory initialize automatically on startup.
  4. `pytest` passes `test_health.py` with zero errors.

### T-02 `[iOS]` Xcode Project Scaffolding, Design System Tokens & Clean Structure
- **Blockers:** None
- **Specs to Read:** `Specs/00-index.md`, `Specs/02-ios-architecture.md`, `Specs/05-accessibility-and-ui.md`, and all images in `Design Inspiration/`
- **Scope:**
  - Create `ios/MenuItemVisualizer/` (iOS 17.0+, SwiftUI + SwiftData) with clean modular folders:
    - `App/` (`MenuItemVisualizerApp.swift`, `RootTabView.swift` with `Scan`, `Saved`, `Settings` tabs)
    - `Core/DesignSystem/` (`DesignTokens.swift` with Light/Dark hex colors, typography helpers using `relativeTo:`, `StarburstShape.swift`, `DisclaimerBanner.swift`)
    - `Core/Models/` (`DietaryFlag.swift`, `UserDietaryProfile.swift`, `SavedDish.swift`, `APIDTOs.swift`)
    - `Core/Networking/` (`MenuAPIClient.swift` protocol + base URL config)
    - `Core/OCR/` (placeholder `VisionOCRService.swift`)
    - `Features/Scan/`, `Features/Saved/`, `Features/Profile/` (placeholder views)
- **Acceptance Criteria:**
  1. Project builds cleanly for iOS 17.0+ Simulator in Xcode with zero warnings/errors.
  2. SwiftData `ModelContainer` initializes with `UserDietaryProfile` and `SavedDish`.
  3. `DesignTokens.swift` defines all Light/Dark colors and typography styles from `05-accessibility-and-ui.md` and compiles cleanly.
  4. `RootTabView` renders 3 accessible tabs (`Scan`, `Saved`, `Settings`) with `≥ 44×44 pt` targets.

---

## Backend Vertical Slices

### T-03 `[Backend]` Menu Parsing, Translation & Allergen Inference (`POST /v1/menus/parse`)
- **Blockers:** T-01
- **Specs to Read:** `Specs/03-backend-api.md`, `Specs/04-allergens-and-safety.md`
- **Scope:**
  - Implement `POST /v1/menus/parse` end-to-end:
    - LLM service (`google-genai` or configured provider) using Structured Outputs enforcing `DietaryFlag` enum values.
    - Auto-detect menu language, translate dish names & descriptions into `target_language`.
    - Generate `image_search_query` for generic-with-ingredients titles (e.g., `"Daily Soup: Roasted tomato..."`) and creative/branded titles (e.g., `"Cowboy Ribeye"`).
    - Populate `commonly_contains`, `may_contain`, and `uncertainty_note` (for truly vague items without descriptions). Never mark a dish "safe."
- **Acceptance Criteria:**
  1. `POST /v1/menus/parse` validates request JSON and returns the exact schema in `03-backend-api.md`.
  2. Generic titles with descriptions produce ingredient-based `image_search_query` and inferred allergens; truly vague titles without descriptions set `uncertainty_note`.
  3. Unit tests (with mocked LLM responses) verify schema validation, enum enforcement, and vague-dish handling.

### T-04 `[Backend]` Currency Conversion & Daily Exchange Rate Cache
- **Blockers:** T-03
- **Specs to Read:** `Specs/03-backend-api.md`
- **Scope:**
  - Implement `CurrencyService` backed by SQLite `exchange_rates` table (24-hour TTL, fetching from a free rate API like Frankfurter/ECB).
  - Integrate `target_currency` and `source_currency_override` into `POST /v1/menus/parse` to compute `converted_price_text` (e.g., `"~$17.40"`) when `price_currency_code` is unambiguous.
  - Gracefully omit `converted_price_text` if currency is ambiguous (`$`) without override or if rates are unavailable offline.
- **Acceptance Criteria:**
  1. Unambiguous currencies (e.g., `16€` → `EUR` to `USD`) return `converted_price_text` prefixed with `~`.
  2. Ambiguous prices without `source_currency_override` return `converted_price_text: null`.
  3. Exchange rates are cached in SQLite and reused within 24 hours without redundant network calls; unit tests verify cache hit, expiry, and offline fallback.

### T-05 `[Backend]` Stock-First Image Lookup, Cache & On-Demand AI Image Generation
- **Blockers:** T-03
- **Specs to Read:** `Specs/03-backend-api.md`
- **Scope:**
  - Implement SQLite `image_cache` table keyed on normalized/hashed `image_search_query`.
  - During `POST /v1/menus/parse`: check cache -> query stock photo API (Unsplash/Pexels) -> download & cache hit (`image_status: "ready"`, `image_source: "stock"`), or return `image_status: "needs_generation"` without running AI generation.
  - Implement `POST /v1/dishes/image` for on-demand AI image generation, saving to `./cache/images/` and recording in SQLite (`image_source: "ai_generated"`).
  - Implement `GET /v1/cache/images/{filename}` to serve cached images.
- **Acceptance Criteria:**
  1. `POST /v1/menus/parse` never blocks on AI image generation.
  2. Two different generic specials (e.g., `"Daily Soup: Tomato"` vs `"Daily Soup: Broccoli Cheddar"`) produce distinct cache keys and never collide.
  3. `POST /v1/dishes/image` generates, caches, and returns a valid `image_url` served by `GET /v1/cache/images/{filename}`.
  4. Unit tests (with mocked stock/AI APIs) verify cache hit, stock hit, AI fallback, and static file serving.

---

## iOS Frontend Vertical Slices

### T-06 `[iOS]` Onboarding & Dietary / Language / Currency Profile Flow
- **Blockers:** T-02
- **Specs to Read:** `Specs/01-product-requirements.md`, `Specs/02-ios-architecture.md`, `Specs/04-allergens-and-safety.md`, `Specs/05-accessibility-and-ui.md`, and all images in `Design Inspiration/`
- **Scope:**
  - Implement `OnboardingView` (first launch when `hasCompletedOnboarding == false`, skippable) and `SettingsView` (edit anytime) backed by SwiftData `UserDietaryProfile`.
  - Allow selecting Preferred Language, Home Currency, and `DietaryFlag` items (FDA Big 9 + Religious/Dietary).
  - Apply Editorial Risograph styling (illustrated header, warm cream/charcoal surfaces, dual-encoded chips, AX5 Dynamic Type, `≥ 44×44 pt` targets).
- **Acceptance Criteria:**
  1. First launch shows Onboarding; completing or skipping persists `UserDietaryProfile` in SwiftData and navigates to `RootTabView`.
  2. Settings edits persist across app restarts.
  3. All controls scale cleanly to AX5 without truncation and pass VoiceOver navigation.

### T-07 `[iOS]` Camera / Photo Library Capture + On-Device Vision OCR & Offline Fallback
- **Blockers:** T-02
- **Specs to Read:** `Specs/01-product-requirements.md`, `Specs/02-ios-architecture.md`, `Specs/05-accessibility-and-ui.md`, and all images in `Design Inspiration/`
- **Scope:**
  - Implement `ScanHomeView` with illustrated hero empty state (`Inspo 4` + `Inspo 1–3` motifs), live camera capture button, and `PhotosPicker` import.
  - Implement `VisionOCRService` using `VNRecognizeTextRequest` (orientation normalization, downscaling to max 2400px, `.accurate`, `automaticallyDetectsLanguage = true`, top-to-bottom/left-to-right sorting).
  - Implement offline fallback view displaying raw OCR text blocks + offline banner when the backend is unreachable.
- **Acceptance Criteria:**
  1. User can pick a menu photo from Photo Library (and capture via camera on physical device) and extract text on-device.
  2. If the FastAPI backend is offline/unreachable, the app displays the raw OCR text and the offline banner instead of crashing.
  3. Empty state and offline views follow `05-accessibility-and-ui.md` (AX5, contrast, decorative elements `.accessibilityHidden(true)`).

### T-08 `[iOS]` Menu Results List, Search, Disclaimer Banner & Dual-Encoded Allergen Badges
- **Blockers:** T-03, T-04, T-05, T-06, T-07
- **Specs to Read:** `Specs/01-product-requirements.md`, `Specs/02-ios-architecture.md`, `Specs/03-backend-api.md`, `Specs/04-allergens-and-safety.md`, `Specs/05-accessibility-and-ui.md`, and all images in `Design Inspiration/`
- **Scope:**
  - Wire `MenuAPIClient` to `POST /v1/menus/parse` using `UserDietaryProfile` (`preferredLanguageCode`, `homeCurrencyCode`, `selectedFlags`).
  - Implement `MenuResultsView`: pinned `accentViolet` safety disclaimer banner, capsule search bar, optional source-currency override picker, and section-grouped `DishCard` list.
  - Implement `DishCard`: bilingual names, `priceText` + `convertedPriceText`, `AsyncImage` thumbnail (or clean placeholder if `needs_generation`), profile-matched warnings pinned first with 3-encoding badges (SF Symbol + text + solid/dashed capsule), and AX5 vertical reflow + `accessibilityReduceMotion` spring animations.
- **Acceptance Criteria:**
  1. Scanned menu renders sections and dish cards immediately without waiting for AI image generation.
  2. Matching user-profile allergens are pinned first with solid `2 pt` bordered badges; `may_contain` uses dashed capsules; vague dishes without ingredients show `"Ingredients unclear"`.
  3. Never displays `"Safe"` or `"Allergen-Free"`.
  4. Search filters across both original and translated dish names; AX5 layout stacks image above text cleanly.

### T-09 `[iOS]` Dish Detail Sheet, On-Demand AI Image Generation & Poster Order Card (TTS)
- **Blockers:** T-05, T-08
- **Specs to Read:** `Specs/01-product-requirements.md`, `Specs/02-ios-architecture.md`, `Specs/03-backend-api.md`, `Specs/04-allergens-and-safety.md`, `Specs/05-accessibility-and-ui.md`, and all images in `Design Inspiration/`
- **Scope:**
  - Implement `DishDetailSheet`: large dish photo, `"Generate Preview"` button calling `POST /v1/dishes/image` when `image_status == "needs_generation"`, full description, 2-tier allergen breakdown, and mandatory disclaimer.
  - Implement `"Show / Pronounce"` opening the poster-style **Order Card** (`#141414` background, `#F5F0E6` extra-large original dish name, `#F4B925` 4-point starbursts) + `"Speak"` button using `AVSpeechSynthesizer` with `sourceLanguageCode`.
- **Acceptance Criteria:**
  1. Tapping `"Generate Preview"` fetches an AI-generated image from FastAPI and updates the dish photo in place.
  2. Order Card displays the original menu dish name in high-contrast extra-large text and speaks it in `sourceLanguageCode` when `"Speak"` is tapped.
  3. Works cleanly with VoiceOver, AX5 Dynamic Type, and Reduce Motion.

### T-10 `[iOS]` Save Dish Flow & Offline Saved Dishes History Tab
- **Blockers:** T-08, T-09
- **Specs to Read:** `Specs/01-product-requirements.md`, `Specs/02-ios-architecture.md`, `Specs/04-allergens-and-safety.md`, `Specs/05-accessibility-and-ui.md`, and all images in `Design Inspiration/`
- **Scope:**
  - Add Save/Unsave toggle on `DishCard` and `DishDetailSheet` that persists a `SavedDish` in SwiftData (including downloading & caching `localImageData` bytes for offline viewing).
  - Implement `SavedDishesView` in the `Saved` tab: capsule search bar, illustrated empty state, saved dish list, detail sheet + Order Card access, and delete action.
- **Acceptance Criteria:**
  1. Saving a dish persists it in SwiftData with `localImageData` so it renders with its photo even when offline.
  2. Saved tab supports searching by original/translated name and deleting saved dishes.
  3. Empty state and cards match `05-accessibility-and-ui.md` and `Design Inspiration/` styling.
