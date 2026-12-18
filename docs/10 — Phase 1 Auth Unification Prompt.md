# Phase 1 — Auth Unification + Data Migration + Deployment

> Paste this whole file at the start of a new Code Mode session. This is the largest task in the Sophra merge — combines what was originally Phases 1, 3, and 4 of the merge plan. Expected to span multiple Code Mode sessions; pause for human verification between Stages A, B, C, D.

---

## What this task is

Merge Sophra Schedule (live at `schedule.runsophra.com`) and Sophra Beverage (prototype on local SQLite) into a unified platform under `runsophra.com`. After this phase, Meyhouse managers/supervisors will sign in once at `app.runsophra.com/login` and access both products from a launcher page. Cross-subdomain Supabase cookies make this work — and we already proved that works in the Pre-Phase 1 cookie sharing spike (passed 2026-05-11).

Specifically, this phase:

1. Changes Schedule's Supabase cookie configuration to scope cookies to `.runsophra.com` so they share across subdomains
2. Migrates Beverage's prototype data from local SQLite to Supabase Postgres (the same project Schedule uses)
3. Replaces Beverage's NextAuth + Prisma-on-SQLite stack with Supabase auth + Prisma-on-Postgres
4. Builds a new launcher app at `app.runsophra.com` that owns the unified login + post-login tile picker
5. Repoints Schedule's auth pages (`/login`, `/signup`, `/forgot-password`, `/reset-password`, `/invite`) to redirect to the launcher's equivalents
6. Deploys launcher + Beverage to Vercel under their production subdomains

What this phase does NOT include:
- Brand re-skinning Beverage to match Sophra colors / Inter font / cream chrome (that's Phase 2)
- Any new multi-tenancy / subscriptions / billing infrastructure (deferred indefinitely per merge plan scope decision)
- Touching Schedule's data, schema, RLS policies, scheduling logic, drag-and-drop, etc.

## Context you must read first (in order)

1. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\docs\00 — Sophra Briefing (paste into new session).md`** — Sophra project context: brand, products, business model, who Refet is.
2. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\docs\08 — Merge Plan (Schedule + Beverage).md`** — high-level merge plan and scope decisions.
3. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\scheduling\src\lib\supabase\client.ts`**, **`server.ts`**, **`middleware.ts`** — Schedule's current Supabase setup. Beverage's new setup mirrors this pattern.
4. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\scheduling\src\proxy.ts`** — Schedule's middleware. Beverage will get a similar one.
5. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\scheduling\supabase\migrations\0001_init.sql`** — Schedule's `profiles` table schema. Beverage will read this table to check user roles.
6. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\beverage-management\src\lib\auth.ts`**, **`session.ts`** — Beverage's current NextAuth setup. You'll replace these.
7. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\beverage-management\prisma\schema.prisma`** — Beverage's data model. You'll migrate this from SQLite to Postgres.
8. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\beverage-management\src\app\dashboard\layout.tsx`** and **`src/lib/permissions.ts`** — to understand how auth is consumed in Beverage today.
9. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\cookie-spike\src\lib\supabase\middleware.ts`** (if still on disk) — reference for the cookie domain override pattern that was proven to work in the spike.

## Who I am

Refet Tugay. Owner-operator of Meyhouse Restaurant. Non-developer who built Schedule via Code Mode. How I prefer to work:

- Plain-English explanations, no jargon dumps
- Flag risks BEFORE recommending an approach
- Ask before assuming the answer to any significant question
- Smooth + additive + reversible changes — Schedule is live in production at Meyhouse and must not be disrupted
- Walk through Stages A → B → C → D one at a time; pause for me to confirm each stage is good before starting the next

## Project context — what's already decided

- DNS for `runsophra.com` lives at Cloudflare. New subdomain records use **"DNS only" mode (grey cloud)**, never proxied (orange cloud). Vercel needs grey cloud to issue SSL certs.
- Vercel hosts everything. Schedule is already deployed there.
- Cookie sharing spike PASSED 2026-05-11 in Chrome, Firefox, mobile Safari. Architecture is validated.
- Email service is Resend (Schedule uses Resend's REST API). Beverage will use the same `RESEND_API_KEY` env var.
- Supervisor role is real — Meyhouse has shift leads who use it. Beverage access rule: `role IN ('owner', 'manager', 'supervisor')`. Anyone whose Schedule role is `staff` is rejected by Beverage.
- Single tenant — Meyhouse only. No multi-tenancy work in this phase. Keep Beverage's existing `Organization` and `Membership` Prisma tables (don't refactor 30+ action files); just hard-code one Meyhouse org_id.
- Launcher is a NEW GitHub repo (call it `runsophra-launcher` or whatever) — third repo alongside `scheduling` and `beverage-management`. Lives at `C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\launcher\` on disk.

---

## End state — what works when Phase 1 is done

- `app.runsophra.com/login` — neutral sign-in page (powered by Supabase)
- `app.runsophra.com/` — launcher tile picker. Reads role from Schedule's `profiles` table:
  - staff → immediate redirect to `schedule.runsophra.com/my-shifts`
  - owner/manager/supervisor → render tiles for Schedule and Beverage
- `schedule.runsophra.com` — unchanged functionally; cookie domain is now `.runsophra.com`. Auth pages (`/login`, `/signup`, `/forgot-password`, `/reset-password`, `/invite`) all 302-redirect to the launcher's equivalents.
- `beverage.runsophra.com` — Beverage deployed on Vercel with Supabase auth and Postgres data. Auth-gated to owner/manager/supervisor. All Meyhouse prototype data (recipes, vendors, inventory, etc.) is preserved.
- Multi-tab works: opening Schedule in one tab and Beverage in another keeps both authenticated against the same session.

---

## Stage A — Build (no deployments yet)

**Goal:** all three apps' code is ready to run, tested locally, ready to deploy. Schedule's production is NOT touched yet — only changes to Schedule's code live in a feature branch until Stage C.

### A.1 — Beverage: add Supabase auth alongside NextAuth (don't break anything yet)

In `beverage-management/`:

- Add `@supabase/ssr` and `@supabase/supabase-js` to `package.json` (don't remove NextAuth yet)
- Create `src/lib/supabase/client.ts`, `src/lib/supabase/server.ts`, `src/lib/supabase/middleware.ts` mirroring Schedule's pattern, INCLUDING the cookie domain override:

  ```ts
  // In each Supabase client setup:
  cookieOptions: {
    domain: process.env.NEXT_PUBLIC_COOKIE_DOMAIN, // ".runsophra.com" in prod
    path: "/",
    sameSite: "lax",
    secure: true,
  }
  ```

  And in the `setAll` callback (for server + middleware clients), override `domain` on every cookie set. Look at `cookie-spike/src/lib/supabase/middleware.ts` for the exact pattern that worked in the spike.

### A.2 — Beverage: rewrite session.ts to use Supabase

Rewrite `src/lib/session.ts` so `requireAuth()`, `getOrganizationId()`, etc. return the same shape as before but powered by Supabase:

- `requireAuth()` reads the Supabase user from `createClient()`, then fetches their role from Schedule's `profiles` table (in the `public` schema of the shared Supabase Postgres). If no user → redirect to `app.runsophra.com/login`. If role is `staff` → redirect to `schedule.runsophra.com/my-shifts`. Otherwise return `{ userId, userName, userEmail, organizationId: MEYHOUSE_ORG_ID, role, permissions: {} }`.
- `MEYHOUSE_ORG_ID` is a constant. Pick one approach:
  - Hard-code: `const MEYHOUSE_ORG_ID = "meyhouse"` (string id, used as the org_id in all Beverage queries)
  - Or look up: query `Organization` table for the first/only row, cache result
  - Pick whatever lets the 30+ existing action files keep working without modification.

### A.3 — Beverage: add proxy.ts middleware

Create `src/proxy.ts` that wraps Schedule's `updateSession` pattern. On every request:

1. Refresh the Supabase session (same as Schedule's middleware does)
2. If the path is public (login, etc.) — pass through
3. If no user session — redirect to `app.runsophra.com/login`
4. If user role is not in `('owner', 'manager', 'supervisor')` — redirect to `schedule.runsophra.com/my-shifts`
5. Otherwise pass through to the requested page

### A.4 — Beverage: migrate Prisma schema from SQLite to Postgres

Modify `prisma/schema.prisma`:

```prisma
datasource db {
  provider = "postgresql"
  url      = env("DATABASE_URL")
  schemas  = ["beverage"]
}

generator client {
  provider = "prisma-client"
  output   = "../src/generated/prisma"
}
```

Add `@@schema("beverage")` to every model. This puts all of Beverage's tables in a separate Postgres schema so they don't collide with Schedule's tables in the `public` schema.

Keep `User`, `Membership`, `Organization`, `Invitation` for now. They become dead code but removing them means refactoring 30+ files. Future cleanup, not now.

### A.5 — Beverage: write the SQLite → Postgres data migration script

Create `prisma/migrate-sqlite-to-postgres.ts`:

1. Open the existing SQLite file (`prisma/dev.db`) using `better-sqlite3` (which Beverage already has)
2. Open a Postgres connection (using the same `DATABASE_URL` env var)
3. For each table in `schema.prisma`, query SQLite for all rows, then bulk-insert into Postgres in the `beverage` schema
4. **Important:** preserve primary keys exactly so foreign keys still resolve
5. Handle SQLite's loose typing (e.g., booleans stored as 0/1 integers) → Postgres strict types
6. Skip the `User`, `Membership`, `Invitation` tables (we won't have any data there worth keeping — those were NextAuth test users)
7. For `Organization`: insert exactly ONE row representing Meyhouse, with the constant id matching `MEYHOUSE_ORG_ID`
8. Verify row counts match for every other table; print a summary; fail loudly on any mismatch
9. **Do NOT delete the SQLite file.** Keep `dev.db` untouched as a backup until the migration is verified end-to-end in production.

### A.6 — Beverage: delete NextAuth code

Delete:
- `src/lib/auth.ts` (NextAuth config)
- `src/app/api/auth/[...nextauth]/route.ts`
- `src/app/login/page.tsx` (will become a redirect in Stage C, but for now just delete)
- `src/app/register/page.tsx`
- `src/lib/actions/auth.ts`

Remove from `package.json`:
- `next-auth`
- `@auth/prisma-adapter`
- `bcryptjs`, `@types/bcryptjs`

### A.7 — Build the launcher app at `C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\launcher\`

New Next.js project mirroring the cookie-spike's structure but with the full auth UI:

Files to create:
- `package.json` (Next 16, React 19, `@supabase/ssr`, `@supabase/supabase-js`)
- `tsconfig.json`, `next.config.ts`, `next-env.d.ts`, `.gitignore`, `.env.example`
- `src/proxy.ts` — like Schedule's: refresh session, allow public routes (`/login`, `/forgot-password`, `/reset-password`, `/invite`, `/auth`, `/_next`, `/favicon`), redirect everything else to `/login` if no session
- `src/lib/supabase/{client,server,middleware}.ts` — same pattern as Beverage's, with cookie domain override
- `src/app/layout.tsx`, `src/app/globals.css` — Sophra-branded chrome (use the brand CSS variables — `--brand-cream`, `--brand-olive`, `--brand-brown`, etc. — copy from Schedule's `globals.css`)
- `src/app/page.tsx` — the launcher. Server component:
  - Get user via `supabase.auth.getUser()`. If no user → redirect to `/login`.
  - Fetch user's role from `profiles` table.
  - If role = `staff` → redirect to `https://schedule.runsophra.com/my-shifts`.
  - Otherwise render the launcher: Sophra wordmark in cream chrome, "Welcome back, {fullName}" greeting, two tiles for Schedule and Beverage with "Open Schedule" / "Open Beverage" pill buttons. Use the design from the mockup at `docs/launcher-mockup.html` (or recreate from the merge plan's design language: cream chrome, olive accent, Inter font, pill buttons).
- `src/app/login/page.tsx` — port Schedule's `src/app/login/page.tsx` (uses `supabase.auth.signInWithPassword`). Update redirect target after successful login: instead of `router.push("/")`, push to `/` (which then routes based on role).
- `src/app/signup/page.tsx` — port Schedule's signup page.
- `src/app/forgot-password/page.tsx` + `src/app/forgot-password/actions.ts` — port from Schedule.
- `src/app/reset-password/[token]/page.tsx` + actions — port from Schedule.
- `src/app/invite/[token]/page.tsx` + actions — port from Schedule.
- `src/app/auth/callback/route.ts` — Supabase callback handler. Port from Schedule. Keep the redirect to `next` query param.
- `src/components/Wordmark.tsx` and `src/components/PasswordInput.tsx` — copy from Schedule.

### A.8 — Schedule: minimal cookie domain changes (in feature branch only — NOT deployed yet)

In `scheduling/` on a new feature branch (e.g., `feature/cookie-domain-share`):

- Modify `src/lib/supabase/client.ts`: add `cookieOptions: { domain: process.env.NEXT_PUBLIC_COOKIE_DOMAIN, path: "/", sameSite: "lax", secure: true }` when the env var is set. When empty, behave as today.
- Modify `src/lib/supabase/server.ts`: same, plus override `domain` in the `setAll` callback.
- Modify `src/lib/supabase/middleware.ts`: same.
- Convert `src/app/login/page.tsx`, `src/app/signup/page.tsx`, `src/app/forgot-password/page.tsx`, `src/app/reset-password/[token]/page.tsx`, `src/app/invite/[token]/page.tsx` to server-side redirects (HTTP 302) to the launcher's equivalents. Use `redirect("https://app.runsophra.com/<path>")` from `next/navigation`.
- Keep `src/app/auth/callback/route.ts` as-is on Schedule's subdomain. It still works; the Supabase callback can stay where the project URL points it.

Do NOT merge this branch to main yet. It deploys in Stage C.

### A.9 — Local testing

Run all three apps locally:
- Schedule on `localhost:3000` (no cookie domain — defaults work locally)
- Launcher on `localhost:3001`
- Beverage on `localhost:3002` (set `DATABASE_URL` to the Supabase Postgres connection string)

Confirm:
- You can sign in via the launcher's `/login` and land on `/` showing both tiles
- Clicking each tile takes you to the respective app (running locally)
- Beverage rejects users with `staff` role and lets in owner/manager/supervisor
- All of Beverage's existing pages still load with no broken queries (smoke test through the action files)

**Pause and confirm with Refet that Stage A is good before starting Stage B.**

---

## Stage B — Deploy launcher and Beverage (Schedule's production still untouched)

### B.1 — Cloudflare DNS

In Cloudflare's dashboard, add two CNAME records to `runsophra.com`:
- `app.runsophra.com` → `cname.vercel-dns.com` — **grey cloud / DNS only**
- `beverage.runsophra.com` → `cname.vercel-dns.com` — **grey cloud / DNS only**

### B.2 — Supabase: update allowed redirect URLs

In Schedule's Supabase project: Auth → URL Configuration → add to allowed redirect URLs:
- `https://app.runsophra.com/auth/callback`
- `https://beverage.runsophra.com/auth/callback`
- `https://app.runsophra.com/**` (wildcard, for post-login redirects)
- `https://beverage.runsophra.com/**`

### B.3 — Push launcher and Beverage to GitHub

- Create new private repo for the launcher (`runsophra-launcher` or similar). Push.
- Push the modified `beverage-management/` to its existing repo on a new branch (or main, your choice). The new code is on the branch but not yet deployed.

### B.4 — Run the data migration

Run `prisma/migrate-sqlite-to-postgres.ts` against the Supabase Postgres. Verify row counts. Manually spot-check a few recipes and vendors. **If anything looks off, stop and investigate — do not proceed to deployment.**

### B.5 — Deploy launcher on Vercel

- Add new project, import `runsophra-launcher` GitHub repo
- Env vars:
  - `NEXT_PUBLIC_SUPABASE_URL` = Schedule's Supabase URL
  - `NEXT_PUBLIC_SUPABASE_ANON_KEY` = Schedule's anon key
  - `NEXT_PUBLIC_COOKIE_DOMAIN` = `.runsophra.com`
  - `RESEND_API_KEY` = Schedule's value (for forgot-password emails)
  - `EMAIL_FROM` = same as Schedule
- Custom domain: `app.runsophra.com`
- Wait for SSL cert to issue

### B.6 — Deploy Beverage on Vercel

- Add new project, import `beverage-management` GitHub repo (or update existing if already imported)
- Env vars:
  - `NEXT_PUBLIC_SUPABASE_URL` = same as launcher
  - `NEXT_PUBLIC_SUPABASE_ANON_KEY` = same
  - `NEXT_PUBLIC_COOKIE_DOMAIN` = `.runsophra.com`
  - `DATABASE_URL` = Supabase Postgres connection string (with `?schema=beverage` and `?pgbouncer=true&connect_timeout=15` if using the pooler — confirm format with Supabase docs)
- Custom domain: `beverage.runsophra.com`
- Build will run `prisma generate`; ensure that works

### B.7 — Smoke test new subdomains in isolation

- Open `https://app.runsophra.com/login` → sign in → confirm launcher renders with tiles
- Open `https://beverage.runsophra.com/` → confirm proxy.ts redirects to `app.runsophra.com/login` (since no `.runsophra.com` cookie exists yet — Schedule still scopes its cookies to `schedule.runsophra.com`)
- This is expected: cross-subdomain auth doesn't work until Stage C flips Schedule's config.

**Pause and confirm with Refet that Stage B is good before starting Stage C.**

---

## Stage C — Flip Schedule (the one risky step)

### C.1 — Snapshot Schedule's Supabase database

In Supabase dashboard: Project Settings → Database → Backups. Confirm an automated backup exists from within the last few hours. If not, take a manual snapshot via `pg_dump`. Save the dump file outside the project folder.

### C.2 — Deploy Schedule with cookie domain changes

- Merge `feature/cookie-domain-share` to main
- In Vercel's Schedule project, add env var: `NEXT_PUBLIC_COOKIE_DOMAIN` = `.runsophra.com`
- Push to trigger deploy
- Watch the deploy logs; confirm no errors

The moment this deploys: every browser that was authenticated to `schedule.runsophra.com` will find its cookies invisible. Next page load → bumped to `/login`, which now redirects to `app.runsophra.com/login`. Users sign in once, get a `.runsophra.com`-scoped cookie, and from then on cross-subdomain auth works.

### C.3 — Update marketing site

In `runsophra-website/`: update the cream nav's "Sign in" pill to point at `https://app.runsophra.com/login` instead of `https://schedule.runsophra.com/login`. Deploy.

---

## Stage D — Verification

Manual smoke test, ideally with a few real test accounts of different roles. As each role:

- Sign in via `app.runsophra.com/login`
- Confirm correct routing:
  - Staff → straight to `schedule.runsophra.com/my-shifts`, never sees launcher
  - Owner/Manager/Supervisor → lands on `app.runsophra.com/` launcher
- From launcher: click Schedule tile → confirm no re-login on `schedule.runsophra.com`
- Open `beverage.runsophra.com` in a NEW tab → confirm signed in, all data present
- Visit Beverage as a staff user → confirm redirect back to Schedule (access denied)
- Open Schedule and Beverage simultaneously in two tabs → confirm both work without conflicts
- Test the auth flows that go through the launcher: sign up (if Refet wants this preserved), forgot password (email arrives, link works), reset password
- Sign out → confirm returns to `runsophra.com`

If any of the above fails, stop. Capture what you saw and bring it back to a Cowork planning session.

---

## Rollback procedure (per stage)

- **Stage A:** code stays in feature branches. No production impact. Revert by deleting the branches.
- **Stage B:** delete the two Vercel deployments. Cloudflare records can stay (they're harmless). The data in Supabase Postgres can stay (Beverage's tables in the `beverage` schema don't affect Schedule). SQLite backup is untouched.
- **Stage C:** revert the cookie config commit on Schedule. Remove `NEXT_PUBLIC_COOKIE_DOMAIN` from Vercel env. Redeploy Schedule. Cookies return to `schedule.runsophra.com` scope. Everyone has to log in once more (but they already had to when we deployed Stage C). Launcher and Beverage continue to exist as standalone deployments; just no cross-subdomain auth.

---

## Risks to actively mitigate

1. **The 30+ action files in Beverage all call `requireAuth()`.** Keep that function's return signature identical (same keys, same types). Test by clicking through every page of Beverage in Stage A.9 local testing before Stage B.
2. **SQLite → Postgres migration is one-shot.** Do NOT delete `dev.db` until Stage D verification passes. If something's wrong with the migrated data, we re-run the script with fixes.
3. **The launcher's auth pages are ports of Schedule's.** A subtle bug here means nobody can sign in — catastrophic. Test sign-in / sign-up / forgot-password / reset-password / invite acceptance against a test Supabase project before Stage B if possible.
4. **The Supabase redirect URL allow-list.** Must add the new subdomains before Stage B.7 smoke test, otherwise the auth flow rejects redirects to them.
5. **Cookie domain config on Schedule (Stage C.2).** Test this on a Vercel preview deployment FIRST. Don't merge to main until preview deploy shows the cookie domain change works.

## What NOT to do

- Don't refactor Beverage's 30+ action files unless absolutely necessary. Keep `requireAuth()` returning the same shape.
- Don't modify Schedule's RLS policies, migrations, or any non-auth code.
- Don't change the cookie domain on Schedule (Stage C) until launcher and Beverage are confirmed working in Stage B.
- Don't delete the SQLite `dev.db` file at any point in this phase. It's our backup.
- Don't add multi-tenancy. Single-tenant scope is locked. If you see code that suggests "let's prepare for multi-tenant," redirect that energy to shipping single-tenant first.
- Don't touch the brand chrome / styling of Beverage. That's Phase 2.

## Heads-up for Refet before Stage C deploys

When Stage C goes live, every Meyhouse staff member currently signed into Schedule will get bumped to the login screen on their next page load. They'll sign in once via `app.runsophra.com/login` and from then on everything works. Worth a Slack/text to your managers and a sticky note at the host stand the day of deploy:

> "Sophra moved sign-in to a new page. Tomorrow you'll see the login screen — just sign in like normal at **app.runsophra.com/login**. Bookmark that page. After signing in once, you can use Schedule AND the new Beverage tool."

## Success criteria

Phase 1 complete when ALL of these are true:

1. Refet can sign in once at `app.runsophra.com/login` and access both Schedule and Beverage without re-logging-in
2. Beverage shows all the prototype recipes / vendors / inventory / etc. that were in the SQLite database
3. A staff test user signs in and lands on `/my-shifts` in Schedule, can't access Beverage
4. All of Beverage's existing pages load without errors (smoke test through every action file's pages)
5. Schedule's existing functionality is unchanged (drag-and-drop schedule, lineups, requests, reports, staff management, etc.)
6. Sign-out from any subdomain returns to `runsophra.com`
7. Stages A → B → C → D all completed; each had a human verification checkpoint

## After this phase

Phase 2 (brand re-skin of Beverage) is the only remaining merge work. It's purely visual, no functional changes. Separate Code Mode prompt for that phase will live at `docs/11 — Phase 2 Beverage Brand Re-skin Prompt.md` after this phase completes.

---

## Suggested task tracking for this session

Start by reading the 9 context files listed above. Then create tasks mirroring the stages:

1. Stage A.1: Beverage Supabase clients
2. Stage A.2: Beverage session.ts rewrite
3. Stage A.3: Beverage proxy.ts middleware
4. Stage A.4: Prisma SQLite → Postgres schema migration
5. Stage A.5: Data migration script
6. Stage A.6: Delete Beverage NextAuth code
7. Stage A.7: Build launcher app
8. Stage A.8: Schedule cookie domain feature branch
9. Stage A.9: Local end-to-end test
10. (Pause for Refet to verify Stage A)
11. Stage B.1: Cloudflare DNS records
12. Stage B.2: Supabase allowed redirect URLs
13. Stage B.3: Push to GitHub
14. Stage B.4: Run data migration in prod
15. Stage B.5: Deploy launcher
16. Stage B.6: Deploy Beverage
17. Stage B.7: Smoke test in isolation
18. (Pause for Refet to verify Stage B)
19. Stage C.1: Supabase backup snapshot
20. Stage C.2: Deploy Schedule with cookie config
21. Stage C.3: Update marketing site sign-in link
22. (Pause for Refet to verify Stage C)
23. Stage D: Full cross-subdomain verification

**Start by reading the 9 context files, then come back to me with any questions before beginning Stage A.1. Don't proceed past each Stage's end until I confirm it's good.**
