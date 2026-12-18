# 12 — Database Backup & Restore Procedure

**Project:** RFT Schedule Tool (Supabase, `rcigqnzxikslmswszqvo`, us-west-2)
**Covers:** `public` schema (Schedule — live production, 72 staff, 2,543 shifts) and `beverage` schema (Beverage — live data: 877 inventory items, 258 SKUs, recipes, vendors, orders)
**Written:** 2026-07-09. Do a backup BEFORE any migration, schema change, or deploy that touches the database.

---

## A. Quick backup (before any risky change)

1. Go to https://supabase.com/dashboard → project **RFT Schedule Tool** → **Database** → **Backups**.
2. Check the most recent automatic daily backup exists and note its timestamp.
3. For a manual snapshot right now, use the CLI from any terminal:

```bash
# One-time setup
npm install -g supabase
supabase login

# Dump everything (roles, schema, data) — run all three
supabase db dump --db-url "$DB_URL" -f schema.sql
supabase db dump --db-url "$DB_URL" -f data.sql --data-only
```

Where `DB_URL` is the connection string from Dashboard → Project Settings → Database → Connection string (use the **session pooler** URI with your database password).

4. Store the dump files somewhere OUTSIDE the project folders (e.g. a `Sophra Backups` folder in OneDrive), named by date: `2026-07-09-schema.sql`, `2026-07-09-data.sql`.

## B. Restore (if something goes wrong)

1. **Stop and think first.** If only one table is damaged, restore just that table — don't wipe everything.
2. Full restore from dashboard: Database → Backups → pick the backup → **Restore**. This replaces the entire database with that snapshot; anything written after the snapshot is lost.
3. Full restore from CLI dump files:

```bash
psql "$DB_URL" -f schema.sql
psql "$DB_URL" -f data.sql
```

4. After restore, verify: log into schedule.runsophra.com as owner, check this week's schedule renders; open Beverage, check inventory counts look right.

## C. Rules of thumb

- Backup before: Prisma migrations, Supabase migrations, auth changes, bulk imports (Toast/OpenTable CSVs), anything in a Phase doc.
- Do risky changes on quiet mornings, never before/during Friday–Saturday dinner service.
- Schedule is live with real staff accounts — treat every schema change as production surgery.

---

## D. KNOWN SECURITY ISSUE — Beverage tables have no RLS (found 2026-07-09)

Supabase flags this as **critical**: all 24 `beverage.*` tables have Row Level Security disabled, while all `public.*` (Schedule) tables have it enabled. If the `beverage` schema is exposed to the client API, anyone with the anon key could read or modify beverage data.

**Do NOT just run the fix blindly** — enabling RLS without policies blocks all client access and could break the Beverage app. Correct sequence (a Code Mode task):

1. Check how Beverage connects: direct Postgres connection via Prisma (bypasses RLS) vs. Supabase client (subject to RLS).
2. Check Dashboard → Project Settings → API → Exposed schemas. If `beverage` is NOT exposed, the immediate risk is low, but RLS should still be enabled as defense-in-depth.
3. On a test branch: enable RLS on all beverage tables, add policies mirroring the access rule from doc 10 (only owner/manager/supervisor per `public.profiles`), test every Beverage page.
4. Then apply to production. Remediation SQL (enable only, policies must be added separately):

```sql
ALTER TABLE beverage."Organization" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."Unit" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."ProductSKU" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."Vendor" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."VendorRep" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."VendorRepLocation" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."User" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."Membership" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."Invitation" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."Category" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."Recipe" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."RecipeIngredient" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."Ingredient" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."IngredientPrice" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."Location" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."StorageArea" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."InventoryItem" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."StockCount" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."OrderList" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."OrderListItem" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."OrderEmail" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."SalesSnapshot" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."SalesItemSale" ENABLE ROW LEVEL SECURITY;
ALTER TABLE beverage."SalesMenuGroupSale" ENABLE ROW LEVEL SECURITY;
```

## E. Other key security notes (from 2026-07-09 audit)

- Old hardcoded Resend key `re_deLj...` (was in archived Beverage copy) → **revoke it at resend.com → API Keys**. Current apps use a different key, so nothing breaks.
- `SUPABASE_SERVICE_ROLE_KEY` must live only in Vercel env vars, never in files in these folders.
- `SalesSnapshot` / `SalesItemSale` / `SalesMenuGroupSale` tables already exist (empty) — reuse them for the Toast CSV import instead of designing new tables.
