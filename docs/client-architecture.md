# MenuLens — iOS Client Architecture

This document defines the client-side architecture for **MenuLens**, a native iOS application built with SwiftUI, SwiftData, Apple Vision, and DeviceCheck App Attest. It aligns with [server-and-database-design.md](file:///Users/ShavaughnDunson/Dev/Menu%20Item%20Visualizer/docs/server-and-database-design.md) and [menulens_ui_design_specification.md](file:///Users/ShavaughnDunson/Dev/Menu%20Item%20Visualizer/mockups/menulens_ui_design_specification.md).

---

## 1. Architecture Goals & Principles

- **Native iOS Tooling**: Built in Swift / SwiftUI (targeting iOS 17+) using on-device Apple frameworks (`Vision`, `AVFoundation`, `PhotosUI`, `SwiftData`, `DeviceCheck`).
- **Safety-First Allergen Matching**: The client never labels any dish as "safe", "vegan", "vegetarian", or "gluten free". It only surfaces warnings and prompts users to confirm with restaurant staff.
- **Offline-First Saved Menus**: Saving a menu persists all dish metadata, flags, and downloaded dish photos locally via SwiftData and on-disk image storage so saved menus remain fully functional without network access.
- **Accessibility & Midnight Kitchen UI**: Optimized for dim restaurant lighting with stepped midnight-navy surfaces, non-color-only 3-encoding allergen badges, `44×44 pt` minimum tap targets, VoiceOver grouping, and Dynamic Type scaling up to **AX5**.

---

## 2. Tech Stack & Frameworks

| Layer | Technology | Responsibility |
| :--- | :--- | :--- |
| **UI & Navigation** | SwiftUI | Declarative views, `TabView` shell, sheets, `FlowLayout` / `ViewThatFits` for AX5 |
| **Local Persistence** | SwiftData + FileManager | Saved menus, dishes, flags, editable restaurant names, and local offline image files |
| **User Preferences** | `@AppStorage` / SwiftData | Target language, active `WarningCode` set, OCR auto-detect, reading comfort |
| **On-Device OCR** | Apple `Vision` (`VNRecognizeTextRequest`) | Extract text lines, confidence scores, and normalized bounding boxes |
| **Camera & Library** | `AVFoundation`, `PhotosUI` | Live viewfinder capture, flash control, Camera Roll picker |
| **Authentication** | `DeviceCheck` (`DCAppAttestService`) + Keychain | One-time device attestation, per-request assertion signing, `X-Dev-Token` for dev |
| **Networking** | `URLSession` (`async/await`) | `POST /v1/scans`, `GET /v1/dishes/{dish_id}/image` polling, image downloads |

---

## 3. Project & Module Structure

```text
MenuLens/
├── App/
│   ├── MenuLensApp.swift              # Entry point, SwiftData ModelContainer, App Attest bootstrap
│   └── RootTabView.swift              # Persistent 3-tab shell (Scan, Saved, Settings) + Onboarding gate
├── DesignSystem/
│   ├── Theme.swift                    # Midnight Kitchen color tokens & Semantic styles
│   ├── Typography.swift               # Alatsi, Instrument Sans, Source Code Pro + relativeTo scaling
│   └── Components/
│       ├── AllergenBadge.swift        # 3-encoding badge (icon + label + border)
│       ├── DietChip.swift             # Selectable allergen/dietary/preset chip (44pt min target)
│       └── StickyHeader.swift         # App mark, subtitle, language/count pill
├── Models/
│   ├── WarningCode.swift              # Canonical 20 warning codes + DietPreset + Shellfish mapping
│   ├── APIDTOs.swift                  # Codable request/response structs matching server contract
│   ├── IssueReport.swift              # Local/outbound model for flagging translations, AI images, etc.
│   └── Persistence/
│       ├── SavedMenu.swift            # @Model: menu_title (editable), timestamps, language pair
│       ├── SavedScanItem.swift        # @Model: original/translated name, price, menu_flags, status
│       └── SavedDish.swift            # @Model: description, ingredients, flags, image_credit, localImagePath
├── Services/
│   ├── OCRService.swift               # VNRecognizeTextRequest + low-confidence JPEG cropper
│   ├── AttestService.swift            # DCAppAttestService + Keychain key_id + assertion signing
│   ├── APIClient.swift                # URLSession client, retry on scan_id, 429/401/offline mapping
│   ├── ImageLoaderService.swift       # Lazy polling for pending dish images + disk caching
│   └── OfflineStorageService.swift    # Downloads dish photos on Save Menu; deletes on Remove/Clear
└── Features/
    ├── Onboarding/
    │   └── WelcomeSetupView.swift
    ├── Scan/
    │   ├── ScanViewModel.swift
    │   ├── ScanEmptyView.swift        # Live viewfinder + Camera Roll + button-only fallback
    │   ├── ScanLoadingView.swift      # OCR & network progress state
    │   ├── ScanResultsView.swift      # Editable menu_title, Save Menu toggle, DishCards, OCR boxes
    │   ├── DishDetailSheet.swift      # Full ingredients, photo credit link, Flag Issue trigger
    │   ├── FlagIssueSheet.swift       # Report wrong translation, AI image, description, or allergen
    │   └── ScanErrorView.swift        # Offline, 429 rate-limit, and server error states
    ├── Saved/
    │   ├── SavedMenusView.swift       # Search, edit restaurant name, open offline, remove
    │   └── SavedEmptyView.swift
    └── Settings/
        └── SettingsView.swift         # Language, presets, all 20 warning codes, AX5 info, Clear Saved
```

---

## 4. Warning Codes, Diet Presets & API Contract

### 4.1 Canonical Warning Codes
The app and server share the exact same 20 `WarningCode` raw string values. Codes are never renamed once shipped, only added.

```swift
enum WarningCode: String, Codable, CaseIterable, Identifiable {
    // 14 EU Allergens
    case milk, egg, peanut, treeNuts = "tree_nuts", gluten, soy, fish
    case crustaceans, molluscs, sesame, mustard, sulfites, celery, lupin

    // 6 Dietary & Religious Blocks
    case pork, beef, meat, alcohol, gelatin, honey

    var id: String { rawValue }
}
```

#### Shellfish & Molluscs Mapping
- In Onboarding and Settings, the **Shellfish** chip is a combined toggle that enables/disables **both** `.crustaceans` and `.molluscs` in the user's active warning set.
- A separate **Molluscs** chip may also be toggled independently in Settings if desired.
- When rendering a warning badge on a dish card, the badge always displays the **specific** code returned by the server (`Contains: Crustaceans` or `Contains: Molluscs`), never a generic "Shellfish" label that hides which one was detected.

### 4.2 Diet Presets (Client-Only Shortcuts)
Diet presets are UI shortcuts in **both Onboarding and Settings** that toggle the corresponding `WarningCode` values on the device. The app never sends preset names to the server and never labels a dish as safe for a diet.

| Diet Preset | Codes Activated |
| :--- | :--- |
| **Vegetarian** | `meat`, `pork`, `beef`, `fish`, `crustaceans`, `molluscs`, `gelatin` |
| **Vegan** | All Vegetarian codes + `milk`, `egg`, `honey` |
| **Gluten Free** | `gluten` |

If the user manually unchecks one of a preset's underlying codes, the preset chip reflects a partial/inactive state rather than overriding the user's manual selection.

### 4.3 Network DTOs (`APIDTOs.swift`)
Matches [server-and-database-design.md](file:///Users/ShavaughnDunson/Dev/Menu%20Item%20Visualizer/docs/server-and-database-design.md):

- **Request**:
  - `ScanRequest`: `scan_id: String` (UUID generated per scan for idempotent retries), `lines: [OCRLine]`, `crops: [LineCrop]`, `target_language: String`.
  - `OCRLine`: `id: Int`, `text: String`, `confidence: Float` (`0...1`), `box: [Float]` (`[x, y, width, height]` normalized).
  - `LineCrop`: `line_id: Int`, `jpeg_base64: String` (sent only for low-confidence lines, max 20 crops, `<= 500 KB` each).
- **Response**:
  - `ScanResponse`: `scan_id: String`, `items: [ScanItem]`, `unread_line_ids: [Int]`, `menu_title: String?` (optional restaurant name extracted from menu header; user-editable on the client).
  - `ScanItem`: `item: MenuItem`, `dish: Dish?`, `status: String` (`"ok"` or `"info_unavailable"`).
  - `MenuItem`: `line_ids: [Int]`, `original_name: String`, `translated_name: String`, `source_language: String`, `price_text: String?`, `menu_flags: [Flag]`.
  - `Dish`: `dish_id: String`, `name: String`, `description: String`, `ingredients: [String]`, `flags: [Flag]`, `reviewed: Bool`, `image_url: String?`, `image_is_ai: Bool`, `image_credit: String?` (author and license text for Wikimedia/Commons photos).
  - `Flag`: `code: String`, `likelihood: FlagLikelihood` (`"listed"`, `"common"`, `"possible"`), `source: FlagSource` (`"menu"`, `"reviewed"`, `"ai"`).
  - `ImageResult`: `status: ImageStatus` (`"ready"`, `"pending"`, `"failed"`), `url: String?`, `is_ai: Bool`, `credit: String?`.

---

## 5. Allergen Matching & Loudness Rules

For each `ScanItem`, the client merges `item.menu_flags` and `dish?.flags ?? []`. Menu flags are additive and never suppress dish flags.

### 5.1 Profile Match Severity (Confirmed vs. Possible)
**Rule**: A **possible** match (`likelihood == .possible`) against any code in the user's active warning set **must look at least as loud as a confirmed warning**. It must never use a muted/quiet background.

| Match Condition | Label Format | Visual Treatment (3-Encoding: Icon + Text + Border) |
| :--- | :--- | :--- |
| **Profile Match (`listed` or `common`)** | `Contains: <Specific Code>` | `exclamationmark.triangle.fill`, `error-container` (`#930013`) fill, `#FFDAD7` text/icon, **2pt solid** `#FFDAD7` border |
| **Profile Match (`possible`)** | `May Contain: <Specific Code>` | `questionmark.circle.fill` (or `exclamationmark.triangle.fill`), `error-container` (`#930013`) fill, `#FFDAD7` text/icon, **2pt dashed** `#FFDAD7` border |
| **Non-Profile Warning (`listed` or `common`)** | `Contains: <Specific Code>` | `exclamationmark.circle.fill`, `tertiary-container` (`#FFC2C7`) fill, `#A22E44` text/icon, **2pt solid** `#A22E44` border |
| **Non-Profile Warning (`possible`)** | `May Contain: <Specific Code>` | `questionmark.circle.fill`, `surface-container-high` (`#0A2A4F`) fill, `#D5E3FF` text/icon, **1.5pt dashed** `#86948C` border |
| **Empty Flags or `info_unavailable`** | `Ingredients Unclear · Confirm with staff` | `info.circle.fill`, `surface-container-high` (`#0A2A4F`) fill, `#BCCAC1` text/icon, **1pt solid** `#3D4A43` border |

---

## 6. Core Client Pipelines

### 6.1 App Attest & Request Signing (`AttestService`)
1. On first network action (or app launch), check Keychain for an existing `key_id`.
2. If absent and `DCAppAttestService.shared.isSupported`:
   - Call `generateKey()`.
   - Fetch one-time challenge from `GET /v1/attest/challenge`.
   - Attest key with `attestKey(keyId, clientDataHash: sha256(challenge))`.
   - Register via `POST /v1/attest/register` and store `key_id` in Keychain.
3. For `POST /v1/scans` and `GET /v1/dishes/{dish_id}/image`, sign the request payload/challenge with `generateAssertion` and attach assertion headers.
4. In local development builds, attach `X-Dev-Token` when configured.

### 6.2 On-Device OCR & Scan Pipeline (`OCRService` + `ScanViewModel`)
1. **Image Acquisition**: User captures a menu photo via `AVFoundation` or selects one via `PhotosPicker`.
2. **On-Device OCR**: `OCRService` runs `VNRecognizeTextRequest` (`.accurate`, `usesLanguageCorrection = true`) on the `CGImage`.
   - Maps each `VNRecognizedTextObservation` to `OCRLine` with sequential `id`, `text`, `confidence`, and Vision-to-UI normalized `box`.
   - Filters lines with `confidence < 0.75` (up to 20 lines), crops their bounding rects from the source image, and compresses to JPEG (`<= 500 KB` base64) as `LineCrop`.
3. **API Call (`POST /v1/scans`)**:
   - Generates a fresh `scan_id = UUID().uuidString`.
   - Transitions UI to `ScanLoadingView`.
   - On transient network timeout, retries with the **same `scan_id`** so server-side caching prevents duplicate rate-limit charges.
4. **Result Presentation**:
   - Renders `ScanResultsView` with `menu_title` (defaulting to `"Untitled Menu"` if `nil`, immediately editable by the user).

### 6.3 Lazy Image Loading & Polling (`ImageLoaderService`)
1. Dish cards start without blocking the scan response on image generation.
2. When a `DishCard` enters the viewport (`.task(id: dish.dish_id)`):
   - If `dish.image_url` is present, fetch and memory/disk cache the image.
   - If `dish.image_url` is `nil` and `status == "ok"`, call `GET /v1/dishes/{dish_id}/image`.
3. Handle `ImageResult.status`:
   - `"ready"`: Download image from `url`, store `is_ai` and `credit`, and render.
   - `"pending"`: Show loading shimmer on the `96×96` thumbnail and poll again after a backoff delay (e.g., `2s`, `3s`, `5s`, capped at ~6 attempts).
   - `"failed"`: Show a clean failed-image placeholder with a **Retry** tap action.

### 6.4 Offline Persistence (`SwiftData` + `OfflineStorageService`)
Saving operates on the **entire menu** (`Save Menu` toggle in `ScanResultsView`):
1. When the user taps **Save Menu**:
   - Create a `SavedMenu` record in SwiftData storing `scan_id`, user-edited `menu_title`, `source_language`, `target_language`, `savedAt`, and child `SavedScanItem` / `SavedDish` / `SavedFlag` records.
   - `OfflineStorageService` downloads every available `image_url` (or waits/retries for pending images if online) and writes the JPEG/PNG bytes to `FileManager.default.urls(for: .applicationSupportDirectory, ...)/MenuImages/{dish_id}.jpg`, storing the relative filename in `SavedDish.localImagePath`.
2. **Offline Viewing**: Opening a `SavedMenu` in the **Saved** tab reads exclusively from SwiftData and `localImagePath`—zero network calls required.
3. **Cleanup**: Removing a `SavedMenu` or tapping **Clear Saved Menus** in Settings deletes the SwiftData records and removes unreferenced image files from `MenuImages/`.

---

## 7. Screen Architecture (Including Previously Missing States)

### 7.1 Onboarding (`WelcomeSetupView`)
- **Safety Disclaimer Banner**: Explicit notice that MenuLens only warns and never marks dishes safe.
- **Spoken / Target Language**: Single-select radio pills (`EN`, `ES`, `FR`, `DE`, `JA`).
- **Diet Presets**: `Vegetarian`, `Vegan`, `Gluten Free` quick-toggle chips.
- **Specific Allergen Flags**: All 14 EU allergens—explicitly including **Celery** and **Lupin** alongside **Shellfish** (maps to `crustaceans` + `molluscs`), **Molluscs**, **Milk / Dairy**, **Peanuts**, **Tree Nuts**, **Eggs**, **Wheat / Gluten**, **Soy**, **Fish**, **Sesame**, **Mustard**, **Sulfites**.
- **Dietary & Religious Blocks**: `Pork`, `Beef`, `Meat / Poultry`, `Alcohol`, `Gelatin`, `Honey`.
- **Reading Comfort & CTA**: Dynamic Type comfort toggle + **Start Scanning Menus** button.

### 7.2 Scan Tab States
1. **Pre-Scan (`ScanEmptyView` / `ScanEmptyButtonView`)**: Active diet summary banner, live viewfinder with alignment reticle, flash & Camera Roll buttons, or button-only fallback.
2. **Scan Loading (`ScanLoadingView`)**: Shown after capture/selection while on-device OCR and `POST /v1/scans` run. Displays step progress ("Reading menu text…", "Analyzing dishes & allergens…") and a **Cancel** action.
3. **Scan Results (`ScanResultsView`)**:
   - **Editable Restaurant Name**: Tappable `menu_title` header with inline edit (`TextField` / pencil icon) so users can name or correct the restaurant before or after saving.
   - **Save Menu Toggle**: Persists menu + downloads photos for offline use.
   - **Dish Cards**: `96×96` thumbnail (showing **Photo Loading**, **Photo Failed + Retry**, or loaded image with `Photo` / `AI` badge), original name + price, translated name in `#AAFFD8`, 1–2 line description, 3-encoding allergen badges, and tap/long-press to open **Dish Detail**.
4. **Error / Offline / Rate-Limit (`ScanErrorView`)**:
   - **Offline**: Clear message that scanning requires an internet connection, with a direct CTA to **View Saved Menus** offline.
   - **Too Many Requests (`429`)**: Friendly rate-limit cooldown banner explaining scan limits and offering a retry once the cooldown passes.
   - **Auth / Attestation Error (`401`)**: Triggers silent key re-attestation or prompts the user to retry if device verification failed.

### 7.3 Dish Detail, Photo Credits & Issue Flagging (`DishDetailSheet` & `FlagIssueSheet`)
- **Dish Detail Sheet** (opened by tapping a Dish Card or via long-press context menu):
  - Full-width dish photo (or AI/failed state) with **Photo Credit** caption/link displaying `image_credit` (author & license for Wikipedia/Wikimedia Commons photos) or `"AI-generated illustration"` when `image_is_ai == true`.
  - Full translated description, complete ingredient list, and full allergen/dietary warning breakdown.
  - **Flag Issue** button opening `FlagIssueSheet`.
- **Flag Issue Sheet (`FlagIssueSheet`)**:
  - Allows the user to report inaccuracies by category:
    - **Wrong Translation** (original vs. translated name)
    - **AI-Generated Image Issue** (inaccurate or misleading AI visual)
    - **Incorrect Description / Ingredients**
    - **Missing or Wrong Allergen Warning**
  - Includes an optional free-text note. Reports are queued locally (SwiftData) until a feedback endpoint is added to the backend.

### 7.4 Saved Tab (`SavedMenusView` / `SavedEmptyView`)
- Search bar filtering by editable restaurant name (`menu_title`) or dish names.
- Whole-menu cards showing local thumbnail, editable restaurant name, language pair, scan date, dish count, allergen alert summary, **Remove**, and **Open Menu** (opens `ScanResultsView` in offline read-only/edit-title mode).

### 7.5 Settings Tab (`SettingsView`)
- Safety notice banner.
- Target language picker + on-device OCR auto-detect switch.
- **Diet Presets** (`Vegetarian`, `Vegan`, `Gluten Free`) + full 20-code grid (EU allergens + dietary/religious blocks).
- Dynamic Type AX5 & 3-encoding badge legend.
- **Clear Saved Menus** destructive action (with confirmation alert, clearing SwiftData + local image cache).

---

## 8. Design System & Accessibility Implementation

- **Colors**: Defined in `Theme.swift` using the exact Midnight Kitchen hex tokens (`#00132C` canvas, `#001C3B` cards, `#AAFFD8` primary CTA/titles, `#930013` / `#FFDAD7` error-container for all profile-matched warnings including `possible`).
- **Typography**: `Alatsi`, `Instrument Sans`, and `Source Code Pro` bundled in `Info.plist` and loaded via `Font.custom(_:size:relativeTo:)` so every text element scales to **AX5**.
- **Adaptive Layouts**: Dish card rows and badge clusters use `ViewThatFits` and a custom SwiftUI `FlowLayout` to reflow vertically at large Dynamic Type sizes without truncation.
- **Screen Readers**: Decorative thumbnails, OCR bounding boxes, and dividers use `.accessibilityHidden(true)`. Each `DishCard` exposes a single combined `.accessibilityLabel` reading translated name, original name, price, and all active warnings in priority order.
