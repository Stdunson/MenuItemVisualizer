# MenuLens — UI & Design Specification (Midnight Kitchen)

This document describes the visual system, color tokens, typography, layout patterns, screen architecture, and accessibility rules used across the **MenuLens** iOS UI.

---

## 1. Design Direction: Midnight Kitchen

MenuLens is built for travelers and diners reading unfamiliar menus in restaurants—often in dim evening lighting. **Midnight Kitchen** uses deep midnight-navy surfaces instead of pure black (preventing text halation on OLED displays) paired with high-contrast light mint-green primary actions and unmistakable multi-encoded allergen badges.

---

## 2. Color Palette & Semantic Roles

All colors meet **WCAG AA** contrast (`≥ 4.5:1` for normal text, `≥ 3.0:1` for large text and UI boundaries).

### Surfaces & Backgrounds (Stepped Dark Navy)
| Token | Hex | Usage |
| :--- | :--- | :--- |
| `surface` / `background` | `#00132C` | Main screen canvas |
| `surface-container-lowest` | `#000E23` | Bottom tab bar, viewfinder frame, photo/AI source tags |
| `surface-container-low` | `#001C3B` | Dish cards, saved menu cards, settings groups, diet banner |
| `surface-container` | `#002042` | Mid-tier tonal containers |
| `surface-container-high` | `#0A2A4F` | Secondary buttons, language pills, "May Contain" / "Unclear" badges |
| `surface-container-highest` | `#19355A` | Inactive switch tracks, viewfinder placeholder surface |

### Primary & Secondary Accents
| Token | Hex | Usage |
| :--- | :--- | :--- |
| `primary` | `#AAFFD8` | Primary CTAs (`Scan Menu`, `Start Scanning Menus`), active tab icon/label, translated dish titles |
| `on-primary` | `#003827` | Text and icons on `primary` fills |
| `primary-container` | `#6EE7B7` | OCR bounding highlights on the menu viewfinder |
| `secondary` | `#7BD0FF` | Diet profile shield icon and secondary highlights |
| `on-secondary` | `#00354A` | Text/icons on `secondary` fills |

### Text & Hairline Borders
| Token | Hex | Usage |
| :--- | :--- | :--- |
| `on-surface` | `#D5E3FF` | Primary headings, original dish names, prices, active labels |
| `on-surface-variant` | `#BCCAC1` | Dish descriptions, subtitles, inactive tab items, timestamps |
| `outline` | `#86948C` | Dashed border stroke for `May Contain` badges |
| `outline-variant` | `#3D4A43` | 1px card borders, section dividers, top/bottom bar hairlines |

### Allergen & Warning States
| Token | Hex | Usage |
| :--- | :--- | :--- |
| `error-container` | `#930013` | Profile-matched allergen badges (`Contains: Shellfish`), selected allergen chips, destructive actions |
| `on-error-container` | `#FFDAD7` | Text, icon, and 2px border on `error-container` badges |
| `tertiary-container` | `#FFC2C7` | Secondary dietary/listed warning badges (`Contains: Alcohol`) |
| `on-tertiary-container` | `#A22E44` | Text, icon, and 2px border on `tertiary-container` badges |

---

## 3. Typography & Dynamic Type

### Font Families
- **Display & Headings (`headline`)**: `Alatsi` — approachable geometric character for screen titles and section headers.
- **UI & Body (`title`, `body`, `label`)**: `Instrument Sans` — high-legibility neo-grotesque for dish names, descriptions, and warning badges.
- **Data & Codes (`mono`)**: `Source Code Pro` (with `tabular-nums`) — prices (`€18`), language pairs (`FR → EN`), and menu counts (`2 menus`).

### Type Scale & SwiftUI Mapping
| Token | Size / Line Height | Weight | SwiftUI Semantic Style |
| :--- | :--- | :--- | :--- |
| `display-lg-mobile` | `28px / 34px` | 400 | `.largeTitle` / `.title` |
| `headline-md` | `22px / 28px` | 400 | `.title2` |
| `title-md` | `17px / 22px` | 600 | `.headline` |
| `body-md` | `15px / 22px` | 400 | `.body` |
| `label-lg` | `14px / 20px` | 600 | `.callout` |
| `label-sm` | `12px / 16px` | 600 | `.caption` |
| `mono-sm` | `13px / 18px` | 500 | `.subheadline.monospacedDigit()` |

> **Dynamic Type Rule:** Custom fonts must use `Font.custom(_:size:relativeTo:)` or `@ScaledMetric` so text scales cleanly up to **AX5**. At accessibility sizes, horizontal rows (thumbnail + dish text, badge clusters) reflow vertically (`ViewThatFits` / `FlowLayout`) so dish names and allergen warnings never clip or truncate.

---

## 4. Layout, Spacing & Shapes

- **Grid & Margins**: Single-column mobile layout (`390px` baseline) with `16px` horizontal page margins and a `4px / 8px` spacing rhythm (`xs: 4px`, `sm: 8px`, `md: 12px`, `lg: 16px`, `xl: 24px`).
- **Elevation Strategy**: Tonal surface steps (`#00132C` → `#001C3B` → `#0A2A4F`) paired with `1px` `outline-variant` (`#3D4A43`) borders instead of heavy drop shadows.
- **Corner Radii**:
  - Cards & camera viewfinder: `16px` (`rounded-lg`)
  - Dish & menu thumbnails: `12px` (`rounded-md`)
  - Source tags (`Photo`, `AI`): `8px` (`rounded-sm`)
  - Primary CTAs, allergen badges, and filter chips: `9999px` (`rounded-full` capsules)

---

## 5. Core UI Patterns & Screen Architecture

### Persistent App Shell (Scan, Saved, Settings)
- **Sticky Top Header**: App mark + title (`MenuLens`), screen subtitle, and a right-aligned pill showing active translation direction (`FR → EN` / `Auto → EN`) or item count (`2 menus`).
- **Fixed Bottom Tab Bar**: 3 tabs (**Scan**, **Saved**, **Settings**) with `44×44 pt` minimum hit targets, filled icon + `#AAFFD8` tint for the active tab, and `#BCCAC1` for inactive tabs.

### 1. Opening Onboarding (`WelcomeSetup`)
Full-screen setup without the bottom tab bar:
1. **Safety Disclaimer**: Prominent banner stating MenuLens only warns about potential allergens and never marks a dish as safe.
2. **Spoken Language**: Single-select radio pills (`English (EN)`, `Español (ES)`, `Français (FR)`, `Deutsch (DE)`, `日本語 (JA)`).
3. **Specific Allergen Flags**: Multi-select chips covering specific allergens (`Shellfish`, `Milk / Dairy`, `Peanuts`, `Tree Nuts`, `Eggs`, `Wheat / Gluten`, `Soy`, `Fish`, `Molluscs`, `Sesame`, `Mustard`, `Sulfites`).
4. **Dietary & Religious Blocks**: Multi-select chips (`Pork`, `Beef`, `Alcohol`, `Gelatin`, `Honey`, `Meat / Poultry`).
5. **Reading Comfort & CTA**: Dynamic Type comfort toggle + full-width **Start Scanning Menus** pill button.

### 2. Scan Tab (3 States)
- **Pre-Scan — Live Viewfinder (`ScanEmpty`)**: Active diet banner, live camera frame with dashed alignment reticle, `44×44` flash and photo library buttons, and a dual-action bottom bar (**Camera Roll** + **Scan Menu**).
- **Pre-Scan — Button-Only Fallback (`ScanEmptyButton`)**: Centered card with **Scan Menu with Camera** and **Upload from Camera Roll** buttons for devices or contexts where an inline live viewfinder isn't used.
- **Scanned Results (`ScanMidnightKitchen`)**:
  - Camera preview with OCR bounding boxes over detected menu lines.
  - Whole-menu header (`Bistro du Marché · 3 dishes detected`) with a **Save Menu** toggle button (saving operates on the entire menu, not individual dishes).
  - **Dish Cards**: `96×96` thumbnail with `Photo` or `AI` source badge, original dish name + price, translated title in `#AAFFD8`, 1–2 line description, and the 3-encoding allergen badge row.

### 3. Saved Tab (2 States)
- **Saved Menus List (`SavedMenus`)**: Search bar + whole-menu cards showing menu thumbnail, restaurant name, language pair, dish preview list, scan timestamp, allergen alert summary, **Remove**, and **Open Menu**.
- **Empty State (`SavedEmpty`)**: Centered card explaining whole-menu saving with a **Scan a Menu** primary CTA.

### 4. Settings Tab (`Settings`)
- Safety notice banner, translation target language + on-device OCR auto-detect switch, full grid of specific allergen and dietary/religious flag chips, Dynamic Type AX5 & badge-encoding info rows, and a **Clear Saved Menus** destructive action at the bottom.

---

## 6. Accessibility & Allergen Safety Rules

### 3-Encoding Allergen Badges (Non-Color-Only)
Every warning badge combines **Icon + Explicit Label + Distinct Border**:
1. **Profile Match / Listed (`Contains: Shellfish`)**: `warning` icon (`exclamationmark.triangle.fill`), solid `error-container` fill, thick **2pt** solid border.
2. **Possible / Uncertain (`May Contain: Dairy`)**: `help_outline` icon (`questionmark.circle.fill`), `surface-container-high` fill, **1.5pt dashed** outline.
3. **Empty / Unknown (`Ingredients Unclear · Confirm with staff`)**: `info` icon (`info.circle.fill`), `surface-container-high` fill, solid hairline border.

### Tap Targets & VoiceOver
- Every interactive control (buttons, chips, switches, tabs) enforces a minimum **44×44 pt** tap target.
- Each Dish Card provides a combined, ordered VoiceOver `accessibilityLabel` (translated name, original name, price, and allergen warnings).
- Decorative thumbnails, OCR reticles, and dividers are hidden from screen readers (`aria-hidden="true"` / `.accessibilityHidden(true)`).
