# Deploy: OpenTable Covers + Toast Import Improvements — Code Mode Prompt

Copy everything in the box below into Code Mode, running in `C:\Sophra\beverage-management`.

---

You are in the repo `C:\Sophra\beverage-management` (Next.js 16 + Prisma; deploys from GitHub `Refettugay/Meyhouse-Wine-Tools`, branch `main`, which auto-deploys to the live Vercel site).

## Goal
Commit and deploy ONLY two already-implemented features from the current working tree:
1. **OpenTable covers import** (new: a Covers page under Pricing Hub that imports OpenTable Reservations CSVs into `CoverSnapshot` / `CoverDay`).
2. **Toast PMIX import hardening** (duplicate-upload guard, persisting real gross/discount/void, error handling).

The repo also contains UNRELATED work-in-progress that must stay uncommitted. Be surgical.

## Stage ONLY these 8 files — nothing else
New:
- `src/lib/covers/opentable-parser.ts`
- `src/lib/actions/covers-upload.ts`
- `src/components/pricing-hub/covers-upload.tsx`
- `src/app/dashboard/pricing-hub/covers/page.tsx`

Modified:
- `prisma/schema.prisma`  (only additions: `model CoverSnapshot`, `model CoverDay`, and two `coverSnapshots CoverSnapshot[]` back-relation lines on Organization and Location)
- `src/components/pricing-hub/pricing-hub-tabs.tsx`  (added a "Covers" tab)
- `src/lib/actions/sales-upload.ts`  (Toast hardening)
- `src/components/pricing-hub/sales-upload.tsx`  (Toast hardening)

DO NOT commit anything else. Explicitly leave uncommitted: `src/app/dashboard/layout.tsx`, `src/app/globals.css`, `src/app/layout.tsx`, `src/components/layout/sophra-rail.tsx`, `src/components/layout/sophra-top-bar.tsx`, `src/components/product/unified-products-page.tsx`, `src/lib/supabase/client.ts`, `src/lib/supabase/middleware.ts`, `src/proxy.ts`, `prisma/inventory-data.json`, `prisma/order-units.json`, `prisma/price-update.json`, the `Meyhosue Master Order Guide*.xlsx` files, and the helper artifacts (`START-Covers-Test.bat`, `2-START-APP.bat`, `dev-log.txt`, `covers-setup-log.txt`, and in `../launcher`: `START-LOGIN.bat`, `launcher-log.txt`).

## Steps
1. Run `git status`. Confirm the 8 files above are present/changed.
2. Run `git diff prisma/schema.prisma` and confirm the ONLY changes are the two new models (`CoverSnapshot`, `CoverDay`) plus the two `coverSnapshots CoverSnapshot[]` back-relation lines. **If schema.prisma has any other change, STOP and report.**
3. Compile check: `npx prisma generate` then `npx tsc --noEmit`. Expect no errors in the covers/sales files. **Do NOT run `prisma db push` or any migration** — the `CoverSnapshot` and `CoverDay` tables ALREADY exist in the Supabase database (created via SQL, with manager-only RLS). This deploy is app code only.
4. Stage exactly the 8 files:
   ```
   git add src/lib/covers/opentable-parser.ts src/lib/actions/covers-upload.ts src/components/pricing-hub/covers-upload.tsx src/app/dashboard/pricing-hub/covers/page.tsx prisma/schema.prisma src/components/pricing-hub/pricing-hub-tabs.tsx src/lib/actions/sales-upload.ts src/components/pricing-hub/sales-upload.tsx
   ```
5. Run `git status` again and confirm "Changes to be committed" lists ONLY those 8 files. If anything else is staged, unstage it.
6. Commit:
   ```
   git commit -m "Add OpenTable covers import + harden Toast PMIX import (dedupe, gross/discount/void, error handling)"
   ```
7. Push (triggers the Vercel production deploy):
   ```
   git push origin main
   ```
8. Watch the Vercel build. It runs `prisma generate && next build`, so the deployed Prisma client will include the new `CoverSnapshot`/`CoverDay` models automatically. Confirm the build succeeds.
9. Verify on the live site: open the beverage app → Pricing Hub → **Covers**, confirm the page loads. Then upload an OpenTable Reservations CSV and confirm covers save. Also smoke-test Pricing Hub → **Sales Data** (that file was modified).

## Notes
- The database tables already exist with RLS, so no schema migration should run — do not let the build or any step run `prisma migrate` / `prisma db push`.
- If the build fails on a Prisma "drift" or migration check, do NOT force a db push; report back instead.
- Timing: this is a live production app used by staff. It's being deployed on a Saturday at the owner's request; if it's near dinner service, consider holding until a quiet morning. A full DB backup from 2026-07-09 is in `C:\Sophra\_backups`.
