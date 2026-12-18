# 13 — Beverage RLS Fix (applied 2026-07-11)

**Project:** RFT Schedule Tool (Supabase, `rcigqnzxikslmswszqvo`)
**Status:** DONE — applied to production 2026-07-11. Closes the critical security item from doc 12 §D.

## What the problem was
All 24 `beverage.*` tables had Row Level Security (RLS) disabled, while every `public.*` (Schedule) table had it enabled. Supabase flagged this as critical.

## What we found before touching anything (why it was safe)
1. **The Beverage app connects as the `postgres` role via Prisma** (`DATABASE_URL` → `postgres.rcigqnzxikslmswszqvo@...pooler.supabase.com`). That role has `rolbypassrls = true`, so it ignores RLS entirely. Enabling RLS therefore cannot break the app.
2. **The anon/browser Supabase key is used only for login** (reading `public.profiles`); it never queries beverage tables. Confirmed by code search in `beverage-management/src`.
3. **The beverage schema was not actually exposed** to the API roles anyway: `anon`, `authenticated`, and `service_role` all lack `USAGE` on the `beverage` schema and have no table grants. So live exposure was effectively nil; this fix is defense-in-depth that also clears the advisor warning.
4. A full verified DB backup existed first (`C:\Sophra\_backups\2026-07-09`).

## What was applied
Migration `enable_rls_beverage_schema`: for every `beverage.*` table, `ENABLE ROW LEVEL SECURITY` plus two policies mirroring the Schedule app's access rule (`public.is_manager()` = role in owner/manager/supervisor):
- `<table>_read_manager` — `FOR SELECT TO authenticated USING (public.is_manager())`
- `<table>_write_manager` — `FOR ALL TO authenticated USING (public.is_manager()) WITH CHECK (public.is_manager())`

## Verification
- 24/24 beverage tables: RLS enabled, 2 policies each.
- Security advisor: the critical "RLS disabled" lints for beverage tables are gone.
- Beverage app unaffected (postgres role bypasses RLS).

## How to roll back (if ever needed)
For each beverage table: `ALTER TABLE beverage."<Table>" DISABLE ROW LEVEL SECURITY;` and `DROP POLICY IF EXISTS "<Table>_read_manager" / "<Table>_write_manager" ON beverage."<Table>";`

## Remaining (lower-priority, pre-existing, NOT from this change)
Supabase still shows WARN-level items, optional to address later: a few functions with mutable `search_path`; several `SECURITY DEFINER` helper functions callable via RPC by anon/authenticated (e.g. `is_manager`, `is_owner`); and Auth "leaked password protection" disabled. None are critical.
