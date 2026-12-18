# 14 — OpenTable Covers Import (built 2026-07-11)

**App:** beverage-management (the costing/finance hub)
**Status:** Code written + database tables created. **Two commands still needed on your Windows machine to finish** (see "Finish & test"). All code is uncommitted so you can review first.

## What it does
Adds a **Covers** page under Pricing Hub that imports OpenTable "Reservations" CSV exports and stores guest counts (covers) per day, split into lunch/dinner. This pairs with the existing Toast **Sales Data** so you can compute spend-per-cover and prime cost.

## How covers are counted (the definition we agreed)
- A "cover" = one guest who actually dined. We sum the party **Size** of each reservation whose **Status** is an attended one (Done, Assumed Finished, Paid, Seated, Bus Table, Entree). Upcoming/unconfirmed rows are excluded.
- **Lunch vs dinner:** by Visit Time, cutoff **5:00 PM** (before = lunch, 5 PM and later = dinner).
- Only aggregate covers are read — **guest names and phone numbers are ignored** and never stored.
- Validated against your Palo Alto export: 36,503 covers (6,529 lunch / 29,974 dinner), 65 rows excluded — matched exactly.

## Where the CSV comes from
OpenTable → Reporting → Reservations → **Export**. OpenTable **emails** the CSV to your restaurant email (it is not an instant download); upload that file on the new Covers page.

## What was created
Database (already applied to Supabase, project rcigqnzxikslmswszqvo):
- Tables `beverage."CoverSnapshot"` and `beverage."CoverDay"`, with manager-only RLS matching the other beverage tables (doc 13).

Code (new files, uncommitted):
- `src/lib/covers/opentable-parser.ts` — CSV parser + aggregation (unit-tested against the real file).
- `src/lib/actions/covers-upload.ts` — server actions (preview, save with duplicate guard, list, delete).
- `src/components/pricing-hub/covers-upload.tsx` — upload UI.
- `src/app/dashboard/pricing-hub/covers/page.tsx` — the page.
- `src/components/pricing-hub/pricing-hub-tabs.tsx` — added a "Covers" tab.
- `prisma/schema.prisma` — added `CoverSnapshot` + `CoverDay` models.

Safety features carried over from the Sales import: duplicate-upload guard (won't silently double-count a location+period), and clean error handling.

## Finish & test (on your Windows machine)
1. Open a terminal in `C:\Sophra\beverage-management`.
2. Run: `npx prisma generate`  ← updates Prisma's client so it knows the new tables. (No database changes; the tables already exist.)
3. Run: `npm run dev`  ← starts the app.
4. In the app: Pricing Hub → **Covers** → select a location → upload the OpenTable CSV → check the preview totals → **Save snapshot**.
5. If it all looks right, commit and deploy the way you normally do.

Note: I couldn't run the app or Prisma from my side — this workspace is Linux and your app's tooling is Windows-only — so step 2–4 are the first real run.
