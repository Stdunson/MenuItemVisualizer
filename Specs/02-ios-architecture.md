# 02 — iOS Architecture & Client Spec

## 1. Platform & Project Structure
- **Minimum Target:** iOS 17.0
- **UI Framework:** SwiftUI
- **Persistence:** SwiftData (local-only)
- **Concurrency:** Swift `async/await` (`URLSession`)

Suggested module/folder layout:
- `App/` — Entry point, `TabView` (`Scan`, `Saved`, `Settings`), SwiftData `ModelContainer`.
- `Features/Scan/` — Camera capture (`AVCaptureSession` or `UIImagePickerController`), `PhotosPicker`, OCR service, Menu Results list, Dish Detail sheet, Order Card view.
- `Features/Saved/` — Saved dishes list, search, detail view.
- `Features/Profile/` — Onboarding & Settings for language and allergen/dietary profile.
- `Core/OCR/` — Apple Vision `VNRecognizeTextRequest` wrapper.
- `Core/Networking/` — `MenuAPIClient` talking to the local FastAPI base URL (configurable in Settings/build config, e.g., `http://127.0.0.1:8000` or LAN IP for physical device testing).
- `Core/Models/` — SwiftData `@Model` classes and Codable API DTOs.

## 2. On-Device OCR Pipeline (Apple Vision)
1. Input: `UIImage` from live camera or `PhotosPicker`.
2. Normalize orientation (`up`) and downscale if excessively large (e.g., max dimension 2400px) to keep memory low.
3. Run `VNRecognizeTextRequest` with:
   - `recognitionLevel = .accurate`
   - `usesLanguageCorrection = true`
   - `automaticallyDetectsLanguage = true` (iOS 16+)
4. Sort recognized observations top-to-bottom, left-to-right (preserving rough reading order) and join into structured text blocks (including normalized bounding boxes `[x, y, width, height]` if helpful for grouping or Phase 2).
5. **Offline Fallback:** If the backend is unreachable or offline, display the raw on-device OCR text blocks in a readable list with a clear banner: *"Offline — connect to translate, visualize dishes, and check allergens."* Saved Dishes remain fully accessible offline.

## 3. SwiftData Local Models

### `UserDietaryProfile`
- `id: UUID`
- `preferredLanguageCode: String` (default: `Locale.current.language.languageCode?.identifier ?? "en"`)
- `homeCurrencyCode: String` (default: `Locale.current.currency?.identifier ?? "USD"`)
- `selectedFlags: [String]` (raw values of `DietaryFlag` enum; see `04-allergens-and-safety.md`)
- `hasCompletedOnboarding: Bool`

### `SavedDish`
- `id: UUID`
- `originalName: String`
- `translatedName: String`
- `sourceLanguageCode: String`
- `dishDescription: String`
- `priceText: String?`
- `convertedPriceText: String?` (e.g., `"~$17.40"`; optional approximate conversion)
- `commonlyContainsFlags: [String]`
- `mayContainFlags: [String]`
- `imageURL: String?`
- `localImageData: Data?` (cached thumbnail/image bytes for offline viewing)
- `imageSource: String` (`"stock"` | `"ai_generated"` | `"placeholder"`)
- `savedAt: Date`

## 4. Image Loading Strategy
- Menu parse response returns dish metadata + `image_url` (if stock/cached hit) and `image_status` (`"ready"` | `"needs_generation"` | `"unavailable"`).
- **Never block menu results on image generation.** Render the dish list immediately as soon as `/v1/menus/parse` returns.
- For dishes with `image_status == "ready"`, load `image_url` asynchronously with `AsyncImage` / `URLCache`.
- For dishes with `image_status == "needs_generation"`, show a clean food placeholder with a **"Generate Preview"** button (or trigger on-demand when the user opens the Dish Detail Sheet) calling `POST /v1/dishes/image`.
