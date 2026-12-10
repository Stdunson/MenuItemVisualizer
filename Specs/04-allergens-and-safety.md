# 04 — Allergens & Dietary Safety Spec

## 1. Core Safety Invariants (Non-Negotiable)
1. **Never Deem a Dish "Safe":** The app must NEVER display labels such as `"Safe"`, `"Allergen-Free"`, `"Peanut-Free"`, `"Halal Certified"`, or `"100% Vegan"`.
2. **Warn-Only Model:** The app only flags when allergens or restricted ingredients *may* or *commonly* appear.
3. **Mandatory Disclaimer Banner:** Every scan results view and dish detail sheet must display a concise, non-dismissible disclaimer: *"Estimates only — always verify ingredients with restaurant staff."*

## 2. Supported Taxonomy (`DietaryFlag`)
All backend responses and local SwiftData models must use this exact enum set:

### FDA Big 9 Allergens
- `dairy` (Milk / Dairy)
- `egg` (Eggs)
- `fish` (Fish)
- `crustacean_shellfish` (Shellfish — Crustaceans)
- `tree_nut` (Tree Nuts)
- `peanut` (Peanuts)
- `wheat_gluten` (Wheat / Gluten)
- `soy` (Soybeans)
- `sesame` (Sesame)

### Religious & Dietary Flags
- `pork` (Contains or commonly cooked with pork/lard)
- `beef` (Contains or commonly cooked with beef)
- `alcohol` (Contains or cooked with alcohol)
- `non_vegetarian` (Contains meat, poultry, seafood, or animal-derived broth/gelatin)
- `non_vegan` (Contains any animal product: meat, dairy, eggs, honey, etc.)

## 3. Two-Tier Warning Model
- **Tier 1 — `commonly_contains`:** Standard recipe almost always includes this ingredient (e.g., `egg`, `dairy`, `pork`, `wheat_gluten` for Pasta Carbonara).
- **Tier 2 — `may_contain`:** Commonly added as garnish, regional variation, cooking oil, or hidden sauce (e.g., `peanut` or `tree_nut` in certain curries/moles, `fish` sauce in Southeast Asian stir-fries, `sesame` oil).

## 4. User Profile Matching & Display Rules
1. **Profile Match Priority:** Any flag in `commonly_contains` or `may_contain` that matches `UserDietaryProfile.selectedFlags` must be **pinned first** and visually emphasized (distinct border, warning icon, and `"Matches Your Profile"` grouping).
2. **Other Flags Still Visible:** Non-matching flags on the dish must still be shown (e.g., in a secondary row or collapsible `"Other Potential Ingredients"` section) so the user can scan for friends/family without hiding risks.
3. **Vague / Unknown Dishes:**
   - **Generic title *with* listed ingredients** (e.g., `"Daily Soup: Roasted tomato, basil, cream"`): Infer `commonly_contains` from the listed ingredients, add relevant `may_contain` warnings for hidden bases (e.g., chicken/beef broth, cross-contamination), and visualize using those ingredients.
   - **Generic or creative title *without* listed ingredients** (e.g., `"Soup of the Day"`, `"House Special"`, or garbled OCR text) where `commonly_contains` + `may_contain` are empty: Display an explicit **Unknown Ingredients** warning badge: *"Ingredients unclear — ask staff before ordering."* Never leave an empty warning area looking like a "safe" dish.
