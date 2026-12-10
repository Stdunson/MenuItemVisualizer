# Menu Item Visualizer — Specification Index

> **Status:** MVP Specification (Ready for Implementation)  
> **Platform:** iOS 17.0+ (Native SwiftUI) + Local Prototype Backend (FastAPI / Python)

## Summary
**Menu Item Visualizer** is an accessible iOS app that helps travelers, international students, and diners with dietary restrictions understand unfamiliar restaurant menus. Users photograph or import a menu; on-device OCR extracts the text, and a local FastAPI backend structures, translates, and infers potential allergens/dietary flags for each dish. Dishes are visualized using a stock/food photo lookup first, with on-demand AI image generation only when no good match exists.

## Tech Stack
- **iOS Client:** Swift 5.9+, SwiftUI, SwiftData (local persistence), AVFoundation / PhotosUI (camera & photo library), Vision (`VNRecognizeTextRequest` for on-device OCR), AVFoundation (`AVSpeechSynthesizer` for dish pronunciation).
- **Backend (Local Prototype):** Python 3.11+, FastAPI, Pydantic v2, SQLite/disk cache (for dish images & parsed results), `.env` for API keys. No user login/auth required for MVP.

## Spec Files
1. [01-product-requirements.md](./01-product-requirements.md) — Target users, MVP user flows, scope, non-goals, and Phase 2 stretch goals.
2. [02-ios-architecture.md](./02-ios-architecture.md) — SwiftUI views, SwiftData models, Vision OCR pipeline, offline fallback, and API client.
3. [03-backend-api.md](./03-backend-api.md) — FastAPI endpoints, JSON schemas, LLM parsing/translation contract, and stock-first + on-demand AI image pipeline.
4. [04-allergens-and-safety.md](./04-allergens-and-safety.md) — Allergen & dietary taxonomy, 2-tier warning model, profile matching, and mandatory safety rules.
5. [05-accessibility-and-ui.md](./05-accessibility-and-ui.md) — Dynamic Type (up to AX5), dual-encoded (non-color-only) warnings, VoiceOver, Order Card UX, and visual design system.
6. [06-implementation-plan.md](./06-implementation-plan.md) — Vertical-slice tickets, blockers, spec references, and acceptance criteria.

> **Agent Ledger:** Always read [state.md](../state.md) first before starting implementation.
