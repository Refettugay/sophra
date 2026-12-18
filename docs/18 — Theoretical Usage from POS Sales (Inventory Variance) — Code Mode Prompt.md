# Theoretical Usage from POS Sales (Inventory Variance) — Code Mode Prompt

Copy everything in the box below into Code Mode, running in `C:\Sophra\beverage-management`.

**Heads up (read before running):** this changes numbers on the live inventory variance report that a real bar reads to judge pour cost and shrinkage. Treat the output as unverified until you've hand-checked one ingredient (Step 4). Don't let staff act on the variance $ until it's validated.

---

You are in the repo `C:\Sophra\beverage-management` (Next.js 16 + Prisma; deploys from GitHub `Refettugay/Meyhouse-Wine-Tools`, branch `main`, which auto-deploys to the live Vercel site).

## Goal
Replace the hardcoded `const theoretical = 0;` in the inventory variance table with a real "theoretical usage" number derived from POS sales: how much of each ingredient the sales data says SHOULD have been consumed since its last count. This drives the Theoretical, Variance, Var $, and efficiency columns that are currently meaningless.

## Background — the data already exists (no schema change, no migration)
The mapping chain is all present in `prisma/schema.prisma`:
- `SalesSnapshot` (periodStart, periodEnd, locationId, organizationId) → has many `SalesItemSale`.
- `SalesItemSale` (qtySold, matchedRecipeId, matchedIngredientId, matchUserConfirmed, matchConfidence).
- `SalesItemSale.matchedRecipeId` → `Recipe` → `RecipeIngredient[]` (ingredientId, amount, unit — the per-serve depletion).
- `SalesItemSale.matchedIngredientId` → a direct ingredient sale (e.g. a bottled beer or wine-by-the-bottle rung in as itself).
- `Ingredient` has `bottleSizeMl` (and the inventory count unit).
- `InventoryItem.lastCountedAt` (period start), `locationId`.

There is currently NO code computing this — grep confirms no "theoretical"/"depletion"/"consumption" calc exists. This task adds it.

## The core calculation (get this right — it's the whole task)
Theoretical usage must come out in the SAME unit the variance row uses for `actualUsage`, which is the inventory count unit (bottles/eaches — same unit as `prev`, `purchased`, `expected`). The recipe amounts are in volume (OZ by default). So:

For one ingredient at one location, over [lastCountedAt → now]:
```
theoretical_volume_ml =
   Σ over matched recipe sales:  qtySold × recipeIngredient.amount(converted to ml)
 + Σ over direct ingredient sales: qtySold × (pour volume in ml — see "Direct hard-liquor pours" below)

theoretical_in_count_units = theoretical_volume_ml / ingredient.bottleSizeMl
```

### Direct hard-liquor pours (SINGLE / DOUBLE / 350ml / 700ml)
Direct ingredient sales here are hard liquor sold by the pour/carafe, NOT full bottles. Parse the size token in the item name (`rawItemName`) and deplete that many ml × qtySold, then divide by `bottleSizeMl` like everything else. **Match tokens case-insensitively** — the POS uses mixed case (SINGLE, single, Double, etc.). Mapping (house standard, verified against the real PMIX item names):
- `single` → 59.15 ml (2 oz)
- `double` → 118.3 ml (4 oz)
- `half bottle` → 350 ml   ← the POS label is literally "Half Bottle", NOT "350ml"
- `full bottle` → 700 ml   ← the POS label is literally "Full Bottle", NOT "700ml"

Real examples from the PMIX: `Yeni Raki Ala SINGLE`, `Yeni Raki Ala DOUBLE`, `Yeni Raki Ala Half Bottle`, `Yeni Raki Ala Full Bottle`, `Efe Black Double`, `Sari Zeybek single`. Only Rakı uses the Half/Full Bottle sizes; other spirits (Vodka, Gin, Tequila, etc.) use only single/double. If a direct-sale item's size token is none of these four, SKIP that row rather than guessing (do NOT fall back to a bottle or a product standardPour). Wine and beer are not sold this way — leave them to the recipe/other path; do not apply this mapping to them.

Rules and edge cases you MUST handle:
- **Unit conversion:** convert `RecipeIngredient.unit` to ml. First search `src/lib/` (e.g. `src/lib/calculations/`, any `units`/`convert` helper) for an existing converter and REUSE it. Only if none exists, add a small one: OZ→29.5735 ml, ML→1, CL→10, DASH→~0.92 ml, BARSPOON→~5 ml, EACH/each-like units → skip (can't convert to volume). Log/skip unknown units rather than guessing.
- **Which sales count:** only `SalesSnapshot` rows for the item's `locationId` OR snapshots with `locationId = null` (org-wide aggregated uploads) — do not double-count if both exist; prefer location-specific when present, otherwise fall back to null-location. Only include snapshots whose `periodStart >= item.lastCountedAt` (if `lastCountedAt` is null, skip the item → theoretical stays 0/undefined, not a wrong number).
- **Count-window mismatch — ship the safe/literal cutoff (DECIDED):** keep the strict `periodStart >= lastCountedAt` rule above. Do NOT pro-rate or partially overlap snapshots that started before the last count. Consequence, and this is intended: with the current data (a single Jan 1–Jun 30 snapshot and counts dated Apr 14) theoretical will correctly stay 0 until sales snapshots dated on/after a count are uploaded. A too-low pro-rated theoretical would show up as fake shrinkage on a live report, which is worse than a blank column. The real fix is a separate task: align sales uploads to count cycles (upload sales for the specific window between two counts). Do not build pro-rating into this prompt.
- **Match quality:** only include `SalesItemSale` rows that are actually matched (`matchedRecipeId` or `matchedIngredientId` non-null). Unmatched sales simply aren't attributable — that's expected and fine.
- **Sub-recipes (house-made):** a `RecipeIngredient` may point to an ingredient that is itself house-made (`Ingredient.subRecipeId` / `isHouseMade`). For THIS pass, treat it as a leaf (deplete the house-made item directly); do NOT recurse into its sub-recipe. Leave a `// TODO: expand sub-recipes` comment. Recursion is a separate task.
- **Missing bottleSizeMl:** if an ingredient has no `bottleSizeMl` (or 0), return theoretical as `null`/skip for that item — never divide by zero.

## Suggested implementation shape
1. New server helper, e.g. `src/lib/inventory/theoretical-usage.ts`:
   ```ts
   // Returns Map<ingredientId, theoreticalUsageInCountUnits> for one location.
   export async function computeTheoreticalUsage(
     orgId: string,
     locationId: string,
     items: { ingredientId: string; lastCountedAt: Date | null; bottleSizeMl: number | null }[],
   ): Promise<Record<string, number>>
   ```
   Efficiency: find the EARLIEST non-null `lastCountedAt` across `items`, fetch all relevant `SalesSnapshot`+`SalesItemSale` (with recipe→ingredients included) for the location since that date ONCE, then attribute per ingredient in memory, respecting each item's own `lastCountedAt` cutoff (only snapshots on/after that item's last count).
2. In `src/app/dashboard/products/page.tsx` (the server component that builds the inventory data), call the helper and pass a `theoreticalUsage: Record<string, number>` prop into `UnifiedProductsPage`.
3. In `src/components/product/unified-products-page.tsx`, add the prop to the component's props type, and in the variance row replace:
   ```ts
   const theoretical = 0;
   ```
   with a lookup, e.g.:
   ```ts
   const theoretical = theoreticalUsage[item.id] ?? 0;
   ```
   (use whatever id key the map is built on — align it with what's in scope for that row; ingredientId). Keep the existing `variance`, `varianceDollars`, and `efficiency` math as-is — they already consume `theoretical`.

## Step 1 — Explore before coding
- Open `prisma/schema.prisma` and confirm the exact field names on `SalesSnapshot`, `SalesItemSale`, `Recipe`, `RecipeIngredient`, `Ingredient` (units, bottleSizeMl, the count-unit field).
- Search `src/lib/` for an existing unit-conversion helper and for how `actualUsage` / count units are derived in `products/page.tsx` and the variance row (~lines 3395–3420 of `unified-products-page.tsx`). Match the count unit exactly so theoretical and actual are comparable.

## Step 2 — Implement per the shape above.

## Step 3 — Build check
```
npm run build
```
Confirm it compiles.

## Step 4 — MANDATORY correctness check (do not skip)
Before deploying, verify against one real ingredient by hand:
- Pick one spirit used in exactly one popular cocktail (e.g. a gin in a single gin cocktail).
- From the sales data, note qtySold of that cocktail since the ingredient's last count.
- Compute by hand: `qtySold × oz_per_serve × 29.5735 / bottleSizeMl` = expected bottles.
- Confirm the app's Theoretical column shows that number (within rounding). If it's off by a factor (≈29.6, ≈33.8, or the bottle size), it's a unit bug — fix before deploying.
Report the hand-check numbers in your summary.

## Step 5 — Commit and deploy (only after Step 4 passes)
Stage only the files you changed (the new helper + `products/page.tsx` + `unified-products-page.tsx`). Confirm `git status` shows only those (unstage any unrelated WIP), then:
```
git commit -m "Compute theoretical usage from POS sales for inventory variance"
git push origin main
```

## Step 6 — Verify on the live site
Open beverage app → Products → Inventory/count mode → confirm the Theoretical, Variance, Var $ columns now show sensible numbers for counted items, and that items with no sales/no last-count show 0 or blank (not garbage).

## Notes
- No schema migration. Do NOT run `prisma migrate` / `prisma db push`.
- Full DB backup from 2026-07-09 is in `C:\Sophra\_backups`.
- Scope kept narrow on purpose: sub-recipe expansion, transfers, and waste are still 0/flat and are separate follow-ups. This prompt only makes `theoretical` real.
- This is the app-code half of TODO #3 (Toast POS). The live Toast API connection + Settings→Integrations page remain separate, larger tasks; this works off already-imported sales data.
