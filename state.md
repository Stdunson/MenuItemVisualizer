# Project State & Agent Ledger

> **STOP & READ THIS FIRST:** Every new agent session must read this file before writing any code.

## 1. Agent Session Protocol
1. **Pick a Ticket:** Find the next `TODO` ticket in the **Ticket Ledger** below whose **Blockers** are all `DONE`.
2. **Read Required Specs:** Read every spec file listed for that ticket.
   - **Frontend Rule:** For any `[iOS]` ticket, you **must** inspect the reference images in `Design Inspiration/` (`Inspo1.jpg`, `Inspo2.jpg`, `Inspo3.jpg`, `Inspo 4.avif`) and follow `Specs/05-accessibility-and-ui.md`.
   - **Separation Rule:** Never mix backend and frontend changes in the same ticket.
3. **Claim the Ticket:** Update the ticket's Status to `IN_PROGRESS` in this file and add your session timestamp/note.
4. **Implement & Verify:** Build cleanly, run tests/simulators, and verify **every** acceptance criterion in `Specs/06-implementation-plan.md`.
5. **Close the Ticket:** Update Status to `DONE`, list files created/modified and verification results in **Session Log**, and leave the repo in a clean, runnable state.

---

## 2. Architecture & Repo Layout Quick Reference
- **iOS Client (`ios/MenuItemVisualizer/`):** iOS 17.0+, SwiftUI + SwiftData (local-only, no login), Apple Vision OCR (`VNRecognizeTextRequest`), `AVSpeechSynthesizer` for Order Card pronunciation.
- **Backend (`backend/`):** Local-only prototype in Python 3.11+ / FastAPI, SQLite + disk cache (`./cache/`), `.env` for API keys.
- **Non-Negotiable Safety & Accessibility Rules:**
  - **Never** deem any dish `"Safe"`, `"Allergen-Free"`, or `"100% Vegan"`. Warn-only model + mandatory disclaimer banner.
  - Allergen badges must use **3 encodings** (SF Symbol + explicit text + solid/dashed capsule shape)—never color-only.
  - Support Dynamic Type up to **AX5**, `≥ 44×44 pt` tap targets, WCAG AA contrast, VoiceOver labels, and `@Environment(\.accessibilityReduceMotion)`.

---

## 3. Ticket Ledger

| ID | Layer | Title | Status | Blockers | Required Specs |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **T-01** | Backend | FastAPI Project Scaffolding & Clean Structure | `TODO` | None | `00-index.md`, `03-backend-api.md` |
| **T-02** | iOS | Xcode Project Scaffolding, Design Tokens & Clean Structure | `TODO` | None | `00-index.md`, `02-ios-architecture.md`, `05-accessibility-and-ui.md`, `Design Inspiration/*` |
| **T-03** | Backend | Menu Parsing, Translation & Allergen Inference (`POST /v1/menus/parse`) | `TODO` | T-01 | `03-backend-api.md`, `04-allergens-and-safety.md` |
| **T-04** | Backend | Currency Conversion & Daily Exchange Rate Cache | `TODO` | T-03 | `03-backend-api.md` |
| **T-05** | Backend | Stock-First Image Lookup, Cache & On-Demand AI Generation | `TODO` | T-03 | `03-backend-api.md` |
| **T-06** | iOS | Onboarding & Dietary / Language / Currency Profile Flow | `TODO` | T-02 | `01-product-requirements.md`, `02-ios-architecture.md`, `04-allergens-and-safety.md`, `05-accessibility-and-ui.md`, `Design Inspiration/*` |
| **T-07** | iOS | Camera / Photo Library Capture + On-Device Vision OCR & Offline Fallback | `TODO` | T-02 | `01-product-requirements.md`, `02-ios-architecture.md`, `05-accessibility-and-ui.md`, `Design Inspiration/*` |
| **T-08** | iOS | Menu Results List, Search, Disclaimer Banner & Dual-Encoded Badges | `TODO` | T-03, T-04, T-05, T-06, T-07 | `01-product-requirements.md`, `02-ios-architecture.md`, `03-backend-api.md`, `04-allergens-and-safety.md`, `05-accessibility-and-ui.md`, `Design Inspiration/*` |
| **T-09** | iOS | Dish Detail Sheet, On-Demand AI Image Gen & Poster Order Card (TTS) | `TODO` | T-05, T-08 | `01-product-requirements.md`, `02-ios-architecture.md`, `03-backend-api.md`, `04-allergens-and-safety.md`, `05-accessibility-and-ui.md`, `Design Inspiration/*` |
| **T-10** | iOS | Save Dish Flow & Offline Saved Dishes History Tab | `TODO` | T-08, T-09 | `01-product-requirements.md`, `02-ios-architecture.md`, `04-allergens-and-safety.md`, `05-accessibility-and-ui.md`, `Design Inspiration/*` |

---

## 4. Session Log
- **2026-12-10:** Initialized `Specs/` (`00`–`06`) and `state.md`. Ready for **T-01** (Backend scaffolding) and **T-02** (iOS scaffolding).
