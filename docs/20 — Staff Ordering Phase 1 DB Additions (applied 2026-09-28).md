# 20 — Staff Ordering: Phase 1 database additions (applied 2026-09-28)

**Project:** RFT Schedule Tool (Supabase `rcigqnzxikslmswszqvo`), schema `beverage`
**Status:** DONE. Applied as Supabase migration `staff_ordering_phase1`.
**SQL + undo:** `beverage-management/prisma/migrations/20260928000000_staff_ordering/` (`migration.sql`, `rollback.sql`)

## Backups taken first (inside the database, locked, not readable by the website)
- `backup_pre_staff_ordering_20260928`: 71 tables, 13,313 rows, taken before the 38 CS/BTL fixes
- `backup_pre_phase1_20260928`: 71 tables, 13,316 rows, taken right before this migration

Each table is copied as `<schema>__<table>`, for example `beverage__Ingredient`. To restore one table, copy its rows back from the backup. Don't wipe everything.
(The local `.env` database password is out of date. Do NOT reset the database password, because the live Beverage site uses it.)

## What was added (additive only: nothing renamed, dropped or changed)
| Object | Purpose |
|---|---|
| `Location.scheduleLocationId` | Links each Beverage store to its Schedule store (all 4 filled in) |
| `OrderCountLink` | Secret staff count-page link per store |
| `OrderingStoreScope` | Who orders for / views which store. Refet: ORDER PA, SV, Meze + VIEW San Ramon. Sarper: ORDER San Ramon |
| `OrderList` +3 columns | submittedById / Name, source |
| `OrderListItem` +14 columns | counted by/at, source, unitIsStaffPick, moved by/at, transfer status + who/when, cost + case-size snapshot |
| `OrderCountEntry` | Full history of every staff count |
| `OrderStaffRequest` | Free-text "something else" lines |
| `OrderEmail` +4 columns | locationId, marked sent by/at |
| `OrderActivityLog` | Who / when / old → new for every staff, manager and Transfers action |

Every new table has RLS turned on with the same manager-only policies as the other beverage tables (doc 13). The Beverage app connects as `postgres`, so nothing in the app changed.

## Product data fixes made the same day (before this migration)
- Grey Goose 1000ml and Bodega Alvear 1927 set to BOTTLE. The 30 others with a case size set to CASE.
- Cointreau: CASE, case size 1000 changed to 6. Madre Espadin: bottle size 750 changed to 1000 ml.
- Whistle Pig Piggy Back: CASE, added to Palo Alto, Sunnyvale and San Ramon at par 3.
- Buffalo Trace, Franzia Sangria, Tenuta di Arceno Chianti marked Inactive.

## Checks
- 5/5 new tables have RLS and 2 policies. All new columns are present. The 4 store links are correct.
- The Supabase security advisor shows no new warnings. The "RLS enabled, no policy" notices on the backup schemas are intentional, because those tables are locked.
