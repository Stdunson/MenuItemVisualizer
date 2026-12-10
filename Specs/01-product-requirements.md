# 01 — Product Requirements

## 1. Problem & Target Users
- **Primary Users:** Travelers and international residents/students encountering unfamiliar dishes, foreign-language menus, or local culinary terms.
- **Secondary Users:** Diners with food allergies, religious dietary restrictions (e.g., no pork, no beef, no alcohol), or low-vision / color-vision accessibility needs.
- **Core Value:** Quickly see what a dish looks like, understand what it is in your own language, and spot potential allergen or dietary risks before ordering.

## 2. MVP Core User Flows

### Flow A: First-Run Dietary & Allergen Profile Setup
1. On first launch, the user is presented with a brief onboarding screen to select their **Preferred Language** (defaults to device locale), **Home Currency** (defaults to device locale), and **Allergens / Dietary Restrictions** (optional, skippable).
2. The user can update this profile anytime in **Settings**.
3. No account creation or login is required.

### Flow B: Scan & Inspect Menu
1. User opens the app to the **Scan** screen and either takes a photo of a menu or imports one from the **Photo Library**.
2. On-device Vision OCR extracts text blocks from the image.
3. Extracted text is sent to the local FastAPI backend, which returns structured menu sections and dishes (original name, translated name, short description, and potential allergen/dietary flags).
4. The app displays a **mandatory safety disclaimer banner** at the top of the results, followed by a **searchable, section-grouped card list** of dishes.
5. Each card shows:
   - Dish photo (stock photo first; or a button/auto-trigger for on-demand AI generation if no stock match exists).
   - **Both** original menu name and translated name, plus original price and approximate converted price in the user's Home Currency (when unambiguous, or after the user selects the menu's currency for that scan).
   - Matching user-profile warnings highlighted prominently, plus other common/potential allergen badges.
6. Tapping a card opens the **Dish Detail Sheet** with:
   - Larger dish photo, full description, and full 2-tier allergen breakdown.
   - **Order Card / Pronounce** button: displays the original dish name in large text for showing to a server and plays audio pronunciation via TTS.
   - **Save Dish** toggle/prompt to save the item locally.

### Flow C: Saved Dishes History
1. Users can view previously saved dishes in a **Saved** tab (persisted locally via SwiftData).
2. Each saved dish retains its original name, translated name, description, cached image, allergen flags, and save date.
3. Users can search or delete saved dishes offline.

## 3. MVP Non-Goals
- User accounts, cloud sync, or social sharing.
- Medical-grade allergen certification or declaring any dish "safe" or "allergen-free."
- Nutritional/calorie tracking or restaurant ordering/payments.
- Production deployment, App Attest, or rate-limiting infrastructure (local FastAPI prototype only).

## 4. Phase 2 Stretch Goals (Out of Scope for MVP)
- **Interactive Menu Photo Inspection:** Tap directly on bounding-box overlays on the original menu photo to inspect a dish instead of scrolling a card list.
- **Quick-Launch Integrations:** Lock Screen widget, Control Center toggle, Action Button / App Intent shortcut for instant launch. *(Note: iOS does not allow third-party apps to automatically intercept or launch from the native Apple Camera app without user action.)*
