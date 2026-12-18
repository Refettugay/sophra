# Fix Prompt — Palo Alto tips "still wrong" is a broken working tree + stale deploy

> For Code Mode. The committed code is CORRECT (V2). The live site is wrong because
> the working tree is corrupted and the build/deploy is failing or stale. This is
> NOT an Excel problem and NOT a math problem.

## Diagnosis (verified)
- **Committed code (HEAD) is complete and correct.** Commits `877139b` (V2 dinner
  support 5%/4.5% barback-conditional), `01b4a60` (roster collapse, PA + Meze),
  `5b158ee` (display Support % aligned to engine + tests). `HEAD:tip-math.ts`
  contains `computeShiftPaloAlto` and `supportNoBarback: 0.045`.
- **Working tree is broken — build cannot succeed:**
  1. `package.json` is **invalid JSON** (dangling comma after
     `"eslint-config-next": "16.2.4",`; line 28 is empty). `node -e
     "require('./package.json')"` throws. → `npm install` / `npm run build` fail.
  2. `src/app/(app)/tips/tip-math.ts` has **412 lines deleted** (the entire Palo
     Alto engine — `computeShiftPaloAlto`, `PALO_ALTO_DEFAULT_RATES`,
     `supportNoBarback`, role map). Uncommitted. Everything imports it, so even
     with package.json fixed, a build would fail.
- **Net effect:** deploys from this working tree fail, so the website serves a
  **stale pre-V2 build** → the owner sees old numbers and concludes "still V1."
- **The Excel is not involved.** The freshly uploaded `…v2-9b72e251.xlsx` is
  **formula-identical** to the repo V2 (0 formula diffs). The site does not read the
  `.xlsx` at runtime — formulas were ported into TS. Re-uploading changes nothing.

## Tasks
1. **Restore the working tree to the good committed state.**
   - `git restore package.json "src/app/(app)/tips/tip-math.ts"` (HEAD versions are
     correct). Review the other uncommitted `M` files — they appear to be
     regressions on top of correct commits; if so, discard them too so the tree
     matches HEAD. Keep anything genuinely new and intended.
   - Verify: `node -e "require('./package.json')"` prints nothing/loads cleanly,
     and `grep -c computeShiftPaloAlto src/app/(app)/tips/tip-math.ts` ≥ 1.
2. **Prove the engine is V2 before deploying.**
   - `npm run test:tips` (tests/pa-tip-math.test.mjs) must pass.
   - The decisive assertion: a **dinner with a bartender and 0 barbacks → support
     4.5% / bartender 1.5%**; with ≥1 barback → 5% / 1%. Add it if missing.
3. **Clean build + redeploy.** `rm -rf .next`, rebuild, deploy. Confirm the deploy
   actually succeeds (don't let a failed build silently keep the old version live).
   Deploy from a **clean committed state**, never from a dirty working tree.
4. **Stop the recurring corruption.** This is the 2nd time `tip-math.ts` lost its
   PA engine in the working tree. There's no sync/mirror script doing it (only
   `test:tips`), so it's an editor/agent leaving the tree dirty. After restoring,
   commit a known-good state and build/deploy from that commit so an unsaved/partial
   edit can never reach production again.

## How the owner verifies on the live site (no code)
- Open a **dinner** with a Core bartender but **no** Bartender Junior/Freshman →
  Support row must read **4.5%** (Bartender **1.5%**). If it reads 5%, the deploy is
  still stale.
- Do **not** judge with a shift that has a barback — V1 and V2 are identical (5%)
  there.
- Do **not** compare app output to the workbook's `Sat1` dinner totals — those cells
  carry manual `+9` / `/2` / typed-Remaining edits, so the app's clean formulas
  won't equal them until the same manual adjustments are entered in the app.
