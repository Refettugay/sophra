# Sophra database

Everything needed to build the Sophra database on an **empty** Postgres/Supabase project, and to prove a build matches production.

```
database/
  snapshot/      Schema as of 2026-12-08, exported from the live catalog, numbered apply order
  migrations/    Changes after the snapshot (timestamp-named, forward + rollback)
  seed/          01_reference.sql (required app data), 02_demo.sql (Demo Restoran, invented)
  ci/            00_supabase_stub.sql - stand-ins for Supabase roles/auth, CI ONLY
  tools/         build-bootstrap.mjs, fingerprint.sql, compare-fingerprint.mjs
  tests/         seed_sanity.sql
  fingerprint.json   Expected schema fingerprint of production
  DEPENDENCIES.md    How tables connect (read before changing anything)
```

## Why a snapshot and not the old migrations

`apps/schedule/supabase/migrations` (0001-0094) and `apps/beverage/prisma/migrations` **cannot rebuild the database**: numbers are missing or duplicated, production has timestamp-named changes the files do not contain, and the beverage hand-written SQL lives outside both. The live catalog is the truth, so the snapshot is generated from it. The old files stay as history.

## Build a new database

You need nothing installed except Node (to build one file) and any way to run SQL (Supabase SQL editor, or `psql`).

1. Create an empty Supabase project. Do not enable anything else.
2. Build the single file:
   ```powershell
   node database/tools/build-bootstrap.mjs            # with Demo Restoran
   node database/tools/build-bootstrap.mjs --no-demo  # reference data only
   ```
   Output: `database/build/sophra-bootstrap.sql` (git-ignored). It is one transaction: all or nothing.
3. Run it in the SQL editor (or `psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f database/build/sophra-bootstrap.sql`).
4. Sign up through the Launcher. The first account becomes `owner`. Demo data has no login on purpose.
5. Point the apps' `.env` files at the project.

Safety: `snapshot/00_prelude.sql` aborts if `public.profiles` or `beverage."Organization"` already exists. The bootstrap is **not** idempotent and will never touch a database that has data.

## What each snapshot file does

| File | Contents |
|---|---|
| `00_prelude` | Empty-database guard, `beverage` schema, extensions (`pgcrypto`, `uuid-ossp` in schema `extensions`) |
| `10_tables` | 60 `public` + 46 `beverage` tables, sequences, identity columns (no constraints yet) |
| `20_constraints` | Primary keys, unique, check |
| `30_foreign_keys` | 195 foreign keys |
| `40_indexes` | 95 indexes not owned by a constraint |
| `50_functions` | 51 functions (tip writers, offboarding, permissions helpers) |
| `60_triggers`, `65_auth_trigger` | 13 triggers + `on_auth_user_created` on `auth.users` |
| `70_rls_policies` | RLS enabled on all 106 tables, 173 policies |
| `80_grants`, `82_function_grants` | Table grants; function `EXECUTE` revokes/grants |
| `85_realtime_storage` | Realtime publication tables, bucket `bar-recipe-photos` |

Ad-hoc backup tables (`public._backup_*`, `public.backup_*`, `beverage._bak_*`) and the `snap_*` schema are **excluded** on purpose: they contain real restaurant data.

## Proving a build is right (the fingerprint)

`tools/fingerprint.sql` returns one JSON row: counts and md5 hashes of columns, constraints, indexes, functions, triggers, policies, table grants and function-execute grants. `fingerprint.json` is production's. CI builds a fresh database and fails on any difference. To check production by hand: run `fingerprint.sql` in the SQL editor, save the result, then `node database/tools/compare-fingerprint.mjs database/fingerprint.json result.json`.

## Making a change

See `migrations/README.md`. In short: new timestamped SQL + rollback, apply to production, re-run the fingerprint, commit the new `fingerprint.json` in the same PR.

## Refreshing the snapshot (when production drifted)

Needed only if someone changed production without a migration file. Re-export each object class from the live catalog the way the existing files are written, regenerate `fingerprint.json`, and let CI confirm a fresh build matches. Keep `migrations/` empty afterwards, since the snapshot already includes those changes.

## Security notes

- `anon` holds `ALL` on many tables. This is safe **only because RLS is on for every table**. Never `disable row level security`; never add a table without enabling RLS and a policy.
- Function `EXECUTE` is deliberate: the 29 `tip_set_*`/kiosk/clock-fix writers are `service_role` only, 12 offboarding/day-closing functions are `authenticated` + `service_role`. A new function is executable by `PUBLIC` by default; revoke it.
- `service_role` keys bypass RLS. Server-only, never in a browser bundle or a repo.
- `Location.scheduleLocationId` has no foreign key. Adding `references public.locations(id)` is a safe future migration once data is verified.

## Known limits of this design

- CI uses plain Postgres with a **stub** of Supabase (`ci/00_supabase_stub.sql`). If Supabase changes `auth` internals, the stub can drift. The fingerprint covers `public`/`beverage` only, not `auth`/`storage`.
- Demo shifts are generated from `current_date`, so the data differs by day (counts do not).
- The snapshot was generated, not replayed from history. If something exists only as data (not schema), it must be in `seed/`.
