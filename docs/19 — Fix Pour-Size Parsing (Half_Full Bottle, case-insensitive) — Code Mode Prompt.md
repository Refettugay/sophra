# Fix Pour-Size Parsing for Theoretical Usage — Code Mode Prompt

Copy everything in the box below into Code Mode, running in `C:\Sophra\beverage-management`.

---

You are in the repo `C:\Sophra\beverage-management` (Next.js 16 + Prisma; deploys from GitHub `Refettugay/Meyhouse-Wine-Tools`, branch `main`, which auto-deploys to the live Vercel site).

## Context
The theoretical-usage feature you just shipped (prompt `docs/18`) parses hard-liquor pour sizes out of POS item names. It was written to look for size tokens `"350ml"` and `"700ml"`, but the real Toast PMIX never uses those strings — the actual item names use **"Half Bottle"** and **"Full Bottle"**, and SINGLE/DOUBLE appear in mixed case. So the current code silently SKIPS every half/full-bottle rakı sale and any mixed-case single/double, undercounting depletion. This was caught by checking the real PMIX (`C:\Sophra\ProductMix_2026-01-01_2026-06-30\Items.csv`) before doing a physical count.

## Goal
Fix the pour-size token parser so it matches the real item names, case-insensitively. No schema change, no migration.

## The correct mapping (verified against the real PMIX)
Parse the size token from the item name **case-insensitively** and deplete `qtySold × ml`, then divide by `bottleSizeMl` as before:
- `single`      → 59.15 ml (2 oz)
- `double`      → 118.3 ml (4 oz)
- `half bottle` → 350 ml   (the POS label is literally "Half Bottle")
- `full bottle` → 700 ml   (the POS label is literally "Full Bottle")

Order the checks so `full bottle` / `half bottle` are tested BEFORE `single`/`double` (they won't collide, but be explicit). If none of the four tokens is present, SKIP the row (do not fall back to a bottle or a product standardPour). Wine and beer are not sold this way — don't apply this mapping to them.

Real item-name examples this must now handle:
`Yeni Raki Ala SINGLE`, `Yeni Raki Ala DOUBLE`, `Yeni Raki Ala Half Bottle`, `Yeni Raki Ala Full Bottle`, `Efe Black Double`, `Sari Zeybek single`, `Beylerbeyi Gobek SINGLE`.

## Steps
1. Find the pour-size parsing added for prompt `docs/18` — most likely in `src/lib/inventory/theoretical-usage.ts` (or wherever `computeTheoreticalUsage` lives). Locate the code that currently tests for `"350ml"` / `"700ml"` and SINGLE/DOUBLE.
2. Replace it with case-insensitive matching (e.g. lowercase the item name once, then test `includes("full bottle")`, `includes("half bottle")`, `\bdouble\b`, `\bsingle\b` in that order). Keep the ml values above.
3. Do NOT change anything else about the calculation (the `periodStart >= lastCountedAt` cutoff, recipe depletion, unit conversion, bottleSizeMl division all stay as-is).

## Verification (do before pushing)
The cutoff still keeps the live Theoretical column at 0.00 for now (the only uploaded snapshot predates the counts), so verify the parser directly instead — write a tiny throwaway check (a script, or a temporary log) that runs the parser over the "Yeni Raki Ala" family and confirms:
- `Yeni Raki Ala SINGLE` (qty 135) → 135 × 59.15 = 7,985 ml
- `Yeni Raki Ala DOUBLE` (qty 39)  → 39 × 118.3 = 4,614 ml
- `Yeni Raki Ala Half Bottle` (qty 10) → 10 × 350 = 3,500 ml
- `Yeni Raki Ala Full Bottle` (qty 3)  → 3 × 700 = 2,100 ml
- Family total ≈ 18,199 ml ≈ 26.0 bottles at 700 ml
Confirm the Half/Full Bottle rows are no longer skipped. Remove the throwaway check before committing. Report the numbers you got.

## Commit and deploy
Stage ONLY the file(s) you changed for this fix — run `git status`, add just those, confirm nothing unrelated is staged, then:
```
git commit -m "Fix pour-size parsing: match Half/Full Bottle + case-insensitive single/double"
git push origin main
```
Watch the Vercel build (`prisma generate && next build`) succeed. Do NOT run any `prisma migrate` / `prisma db push`.

## Notes
- No schema change. App code only.
- This only fixes the parser. Theoretical still reads 0.00 on the live report until a sales snapshot whose period starts on/after a count date is uploaded (separate task: align sales uploads to count cycles).
