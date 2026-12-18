# 22 — Clock In/Out Fix Requests (DB applied 2026-09-29)

Staff tell the manager their Gusto punch is wrong; the manager fixes it in Gusto by hand and marks it here.
**No Gusto integration. Nothing reads or writes shifts, schedules or tips.**

## Backup taken first
- In the database: schema `backup_pre_clock_fix_20260929` — all 45 `public` tables as `public__<table>`, locked (RLS on, no access for the website).
- On disk: `C:\Sophra\_backups\2026-09-29-pre-clock-fix\` — every `public` table as JSON + the schema structure + README.
- Verified: 45 tables, 9,862 rows, row counts and content md5 identical live vs backup; local files re-counted, 0 mismatches.

## Database (additive only)
Migration `0068_clock_fix_requests` (+ `0068_clock_fix_block_change_search_path`, a one-line advisor fix).
Files: `shift-scheduler/supabase/migrations/0068_clock_fix_requests.sql` and `.rollback.sql`.

| Object | Purpose |
|---|---|
| `public.clock_fix_requests` | One row per request. Status pending / fixed / not_fixed, optional manager note, who resolved it + when. |
| `public.clock_fix_request_log` | Append-only history: submitted / fixed / not_fixed / undo. Written only by trigger. |
| Triggers | New rows forced to pending; only status + note can change; resolver stamped automatically; DELETE refused on both tables. |
| RLS | Staff: insert + read only their own. Managers (`public.is_manager()` = owner/manager/supervisor): read all, change status. Anonymous: no access. |

Tested before and after applying (as a real staff member, a second staff member, a manager, a supervisor and anonymous, inside rolled-back transactions): 18/18 checks passed.

## App code
- **Staff** — launcher `app.runsophra.com/tip-entry/<link>`: new [Tip Entry] [Clock Fix] switch at the top. Clock Fix = your name + your own PIN (checked on every call), then the form and "My recent requests". Auto sign-out after 3 idle minutes. Branch `feat/clock-fix`.
- **Manager** — Schedule top nav, after Request History: "Clock Fix" (red badge = pending) and "Clock Fix History". Branch `feat/clock-fix` in shift-scheduler.
- Pay periods: each store's `locations.payroll_anchor_start` (Settings), every 14 days. Today: PA / Meze / San Ramon 2026-06-27, Sunnyvale 2026-06-15.

## Rollback
1. Revert the Clock Fix commits (or redeploy the previous production build in Vercel) for both apps.
2. Then run `0068_clock_fix_requests.rollback.sql` in the Supabase SQL editor. It deletes all clock fix requests — copy them out first if you want to keep them (the file shows how).
