# 05 — Accessibility & UI Spec

> **Design Language:** *"Editorial Risograph & Modernist Folklore"*  
> Synthesizes the clean, airy editorial UI structure and flat-vector hero banners of `Design Inspiration/Inspo 4.avif` with the warm screenprint textures, bold color-blocking, geometric angular framing, botanical silhouettes, and 4-point starburst accents of `Inspo1.jpg`, `Inspo2.jpg`, and `Inspo3.jpg`.

---

## 1. Visual & Low-Vision Accessibility (Non-Negotiable)
- **Dynamic Type:** All text must use semantic SwiftUI text styles (`.title2`, `.headline`, `.body`, `.callout`) and scale cleanly up to **AX5 (Accessibility Extra Extra Extra Large)**.
  - Custom display fonts (if bundled) **must** scale with `Font.custom(_:size:relativeTo:)` or `@ScaledMetric` so AX5 scaling is never bypassed.
  - Layouts must reflow vertically (e.g., `ViewThatFits` or `FlowLayout` for badges, stacking image above text at AX sizes) so text is never clipped or truncated with `...` on dish names or warnings.
- **Minimum Tap Targets:** Every interactive control (buttons, cards, badges, save toggles) must be at least **44×44 pt**.
- **Contrast:** All text and warning badges must meet **WCAG AA** (4.5:1 for normal text, 3:1 for large text/icons) in both Light and Dark Mode.
- **Texture & Decoration Guardrail:** Paper grain, botanical watermarks, and geometric shards may only appear on hero/empty-state backgrounds at low contrast (`≤ 12%` opacity for patterns, `≤ 4%` for grain) and **never** behind small body text, prices, or allergen badges.

---

## 2. Non-Color-Only Differentiation (Color Blindness)
Color must **never** be the sole indicator of warning state or tier. Every badge must combine **3 encodings**:
1. **Icon (SF Symbol):**
   - Profile Match / `commonly_contains`: `exclamationmark.triangle.fill`
   - `may_contain`: `questionmark.circle.fill`
   - Unknown / Unclear: `info.circle.fill`
2. **Explicit Text Label:** e.g., `"Contains: Peanut"`, `"May Contain: Sesame"`, `"Ingredients Unclear"`.
3. **Distinct Shape / Stroke:**
   - Profile Match: Solid high-contrast capsule with thick **2 pt** Ink border.
   - `may_contain`: Dashed or outlined capsule (`1.5 pt` stroke).

---

## 3. VoiceOver & Screen Reader Support
- Every Dish Card must combine its accessibility elements or provide a clear, ordered `accessibilityLabel` (e.g., *"Pasta Carbonara. Original: Pâtes Carbonara. 16 euros, approximately 17 dollars 40. Warning: matches your profile for Pork, Dairy. Also commonly contains Wheat, Egg."*).
- Image previews must have descriptive `accessibilityLabel`s or be marked decorative (`.accessibilityHidden(true)`) when redundant with the dish title.
- Decorative starbursts, palm silhouettes, and geometric dividers must always be `.accessibilityHidden(true)`.
- Warning banners and disclaimers must use `.accessibilityAddTraits(.isHeader)` or `.isStaticText` appropriately.

---

## 4. Color Palette & Semantic Tokens

| Token | Light Mode Hex | Dark Mode Hex | Inspiration & Usage |
| :--- | :--- | :--- | :--- |
| `surfaceCanvas` | `#FAF7F2` (Warm Cream) | `#141414` (Charcoal Ink) | Main scrolling background (`Inspo2`/`Inspo3` cream & charcoal) |
| `surfaceCard` | `#FFFFFF` (Crisp White) | `#1E1E1D` (Elevated Ink) | Dish cards, detail sheets (`Inspo 4` editorial cards) |
| `inkPrimary` | `#141414` (Charcoal Ink) | `#F5F0E6` (Warm Cream) | Primary dish names, headings, 1–2 pt borders |
| `inkSecondary` | `#524B44` (Espresso Gray) | `#C7BFB3` (Warm Stone) | Original menu names, descriptions, hairlines |
| `accentTerracotta` | `#D95D24` (`Inspo1`/`3`) | `#EE7623` (Tangerine) | Primary CTAs, scan shutter ring, active highlights |
| `accentTeal` | `#177E89` (Deep Teal) | `#25A9B8` (Electric Teal) | Secondary actions, "Generate Preview", info pills |
| `accentViolet` | `#6C2D8C` (Royal Violet) | `#9B59B6` (Violet) | Top safety disclaimer bar (`Inspo 4` top banner + `Inspo3`) |
| `accentGold` | `#F4B925` (Starburst Gold) | `#F4B925` (Starburst Gold) | 4-point sparkles, saved-dish star, warm highlights (`Inspo1`/`3`) |
| `accentSage` | `#6D8456` (Deep Sage) | `#B5C69A` (Celadon Sage) | Botanical accents, dietary category chips (`Inspo2`) |
| `warningDangerBg` | `#FDECEB` | `#3B1512` | Profile-match allergen badge background |
| `warningDangerFg` | `#9E1F16` | `#FFB4AB` | Profile-match allergen text/icon (WCAG AA+) |
| `warningCautionBg` | `#FFF3D6` | `#362808` | `may_contain` badge background |
| `warningCautionFg` | `#7A4F01` | `#FFD982` | `may_contain` text/icon (WCAG AA+) |

---

## 5. Typography
- **Display / Screen Titles (Hero Headers & Order Card):**
  - Bold, condensed, modernist geometric presence inspired by *The Blacker the Berry* (`Inspo2`) and *Not Without Laughter* (`Inspo3`).
  - Use **SF Pro Condensed Black** (or a bundled geometric condensed display font such as *Oswald* / *Syne* with `relativeTo: .largeTitle`), tight-to-medium tracking, uppercase or title case for short section headers.
- **Dish Titles & Body Copy:**
  - Use system **SF Pro** (`.headline`, `.subheadline`, `.body`, `.callout`) for maximum legibility at small and AX sizes.
  - **Bilingual Pairing:**
    - **Translated Name:** Prominent (`.headline` / `.title3`, `inkPrimary`, bold).
    - **Original Menu Name:** Secondary (`.subheadline`, `inkSecondary`, clearly labeled).
  - **Price Pairing:** Original `priceText` bolded + `convertedPriceText` (e.g., `~$17.40`) in `inkSecondary`.
- **Editorial Handwritten Accent (Optional, Decorative Only):**
  - Small warm script/serif italic for onboarding/empty-state subtitles (`Inspo3` *"Introduction by..."*), never used for dish names, prices, or warnings.

---

## 6. Layout & Core Components
1. **Top Safety Disclaimer Banner (`Inspo 4` Top Bar):**
   - Full-width, pinned high-contrast bar in `accentViolet` (or `inkPrimary` in Dark Mode) with `#FFFFFF` / `#F5F0E6` text: *"Estimates only — always verify ingredients with staff."*
2. **Illustrated Hero Header (`Inspo 4` + `Inspo 1–3`):**
   - Used on the **Scan** home/empty state and **Onboarding** screens.
   - Features a horizontal flat-vector food/menu illustration with warm skin tones, geometric pedestals, and subtle palm/starburst accents on a clean `surfaceCanvas` ground.
3. **Pill Search & Filter Bar (`Inspo 4`):**
   - Full-capsule search field (`1.5 pt` `inkPrimary` stroke, `surfaceCard` fill) with magnifying glass icon and clear button (`≥ 44 pt` height).
4. **Menu Dish Card:**
   - Rounded `16 pt` `surfaceCard` with `1 pt` `inkPrimary` border (at `15%` opacity in Light Mode, `25%` in Dark Mode) and crisp `1 pt` hairline internal dividers (`Inspo 4`).
   - Dish thumbnail (`88×88 pt` standard, stacks full-width above text at AX sizes) with subtle color-blocked corner accent (`accentGold` or `accentTeal` 4-point sparkle when AI-generated or saved).
   - Dual-encoded allergen badge row using `FlowLayout`.
5. **Poster-Style Order Card / Pronounce Sheet (`Inspo 2` & `Inspo 3`):**
   - Tapping **"Show / Pronounce"** opens a high-contrast, full-width **Order Card** styled like a bold screenprint poster (`#141414` background, `#F5F0E6` extra-large dish title, subtle `#F4B925` 4-point starbursts in corners) so the user can point to the **original menu dish name** for restaurant staff.
   - Includes a prominent `≥ 52 pt` **"Speak"** pill button (`accentTerracotta` fill) using `AVSpeechSynthesizer` configured with `sourceLanguageCode`.

---

## 7. Illustration, Decoration & Motion Rules
- **Motifs:**
  - **4-Point & 6-Point Starbursts (`✦`):** Used sparingly in `accentGold` to highlight newly scanned items, saved dishes, or the black navigation/header bar (`Inspo 4` + `Inspo 3`).
  - **Geometric Shards & Angled Ribbons:** Used behind hero food illustrations or empty-state silhouettes (`Inspo 2`).
  - **Botanical / Palm Linework:** Used subtly in onboarding/empty-state backgrounds (`Inspo 1`).
- **Animations & Motion:**
  - **Card Reveal:** Staggered vertical slide-up + fade (`spring(response: 0.35, dampingFraction: 0.82)`).
  - **Scan Complete / Save Dish:** Subtle `accentGold` starburst scale-pop (`1.0 → 1.25 → 1.0`).
  - **Reduce Motion Compliance:** All springs, staggers, and sparkle animations **must** check `@Environment(\.accessibilityReduceMotion)` and fall back to a simple instant/opacity crossfade when enabled.
