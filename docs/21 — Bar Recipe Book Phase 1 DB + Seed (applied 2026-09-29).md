# 21 — Bar Recipe Book, Phase 1 (applied 2026-09-29)

Spec: `docs/recipe-book/Recipe_Book_Build_Spec.md`. Decisions agreed with Refet before building:

- Tables are named `bar_*` (the costing tables `beverage."Recipe"` / `"RecipeIngredient"` already exist and are untouched).
- "Recipe access" checkbox per position lives on the **launcher Team page** (`app.runsophra.com/team`, collapsible panel above the staff table), not in Schedule settings. Schedule app code is unchanged.
- ONE staff link for the whole group (`beverage.bar_recipe_link`, single row). Store tabs inside the page separate Meyhouse / Meze Kebab.
- Access = active AND (a ticked position OR owner/manager/supervisor). **Owners always get in**, even if inactive or hidden from schedule. Refet's record on 2026-09-29: owner, active, hidden_from_schedule = true.
- The change log is append-only by trigger (UPDATE / DELETE / TRUNCATE refused for every role), not just by missing RLS policies.

## What was done

1. Backup: `backup_pre_recipe_book_20260929` (78 tables, 13,375 rows, 0 mismatches vs live).
2. Migration `bar_recipe_book_phase1` + `bar_recipe_log_fn_search_path` (Supabase MCP). SQL + rollback:
   `beverage-management/prisma/migrations/20260929000000_bar_recipe_book/{migration,rollback}.sql`.
   - `beverage.bar_recipe`, `bar_recipe_ingredient`, `bar_recipe_change_log`, `position_recipe_access`, `bar_recipe_link` — RLS on, manager-only policies (log: select + insert only).
   - `public.recipe_access_positions()` / `public.set_position_recipe_access(...)` — service-role only, used by the launcher.
3. Seed: `node scripts/bar-recipes-seed-sql.mjs` (in beverage-management) from `prisma/seed-data/bar_recipes_seed.json`.
   Idempotent: existing recipe ids are skipped, so re-running never overwrites edits. Loaded 94 recipes / 338 ingredients; a field-by-field md5 of the DB matched the seed file exactly.
   Units: seed "gr" → "g". Storage "Keep In Freezer/Fridge" → `freezer`/`fridge`. Notes arrays → one text per language.
4. Checks: log UPDATE/DELETE/TRUNCATE all refused (tested in a rolled-back block, log is empty); anon key refused on both functions and on the beverage schema; security advisor shows nothing for the new objects.

## Rollback

Run `rollback.sql`. Nothing existing was changed. The launcher panel reads through `recipe_access_positions()`; if the function is gone the panel just shows every position OFF.
