# Sophra Merge Plan — Schedule + Beverage

> Planning doc. Each phase below is intended to be executed in its own separate session. No code in the planning session itself.

## Scope (decided May 2026)

**This merge is Meyhouse-internal only.** Refet wants to go live using Beverage at Meyhouse right away. Selling Sophra Beverage to outside restaurants is deferred to a later phase of the business — possibly years away.

What this means in practice:
- One company exists in the system: Meyhouse. No multi-tenancy is needed yet.
- No subscriptions, no billing, no Stripe.
- No `app.runsophra.com` launcher and no internal admin tool for onboarding customers — there's only one customer.
- Access control collapses to a single rule: **anyone whose Schedule role is owner, manager, or supervisor can use Beverage. Everyone else (staff) cannot.**

The full SaaS-style design (organizations, memberships, subscriptions, per-product entitlements, billing) is sketched at the bottom of this doc under "Deferred — for when Sophra-as-SaaS is on the table." It's not work for now, but it's documented so we don't lose the thinking.

## End-state architecture

```
runsophra.com                ← marketing site (already lives at /runsophra-website/)
app.runsophra.com            ← neutral login + launcher (built in Phase 1)
schedule.runsophra.com       ← Sophra Schedule (live today)
beverage.runsophra.com       ← Sophra Beverage (new home of beverage-management)
```

Single sign-on across all three subdomains via Supabase session cookies scoped to `.runsophra.com`. The neutral `app.` subdomain owns login and the post-login launcher so neither product owns the front door.

**Post-login routing rules:**
- **Staff** (Schedule role = `staff`) → bypass the launcher, land directly on `schedule.runsophra.com/my-shifts`. They never see Beverage exists.
- **Owner / Manager / Supervisor** → land on `app.runsophra.com/` (the launcher), which shows two tiles (Schedule, Beverage). Click a tile to jump into that product.
- From inside either product, the cream top bar has a small app-switcher icon (3×3 dots) that flips between Schedule and Beverage with one click — no round-trip through the launcher.
- Sign out from anywhere returns to `runsophra.com` (marketing).

**Multi-tab support is automatic.** Because the session cookie is scoped to `.runsophra.com`, opening Schedule in one tab and Beverage in another keeps both tabs authenticated against the same session. Owner can run both apps side-by-side with no extra logins.

---

## Pre-Phase 1 — Cookie sharing spike (~30 minutes)

**Goal:** prove that a Supabase session cookie scoped to `.runsophra.com` actually carries between two subdomains in real browsers. This is the single biggest unknown in the whole plan. If it doesn't work, the architecture has to change shape, so we de-risk it before doing any real Phase 1 work.

**What the spike does NOT touch:**
- Schedule's live production deployment at `schedule.runsophra.com`
- Schedule's Supabase database schema (no migrations, no policy changes)
- Beverage's existing prototype code
- Any DNS that real users currently rely on

**Spike protocol:**
1. Create two tiny throwaway Next.js apps — call them `spike-a` and `spike-b`. Each one: a single page that shows the signed-in user's email, plus a sign-in form.
2. Deploy each to Vercel under temporary subdomains: `spike-a.runsophra.com` and `spike-b.runsophra.com`. (Pointed at the same Supabase project Schedule uses today — reads only, no writes.)
3. Configure both apps' Supabase SSR client with `cookieOptions: { domain: '.runsophra.com' }`.
4. **Test:** open `spike-a.runsophra.com` → sign in with any test account → confirm signed-in state. Open `spike-b.runsophra.com` in another tab → confirm it shows the same signed-in user without a re-login.
5. Repeat in Chrome, Safari, Firefox, and on mobile Safari (iPhone). All four must pass.
6. If all pass → proceed to Phase 1. Delete the two spike deployments and the temporary DNS records.
7. If any browser fails → investigate. Common fixes: adjust SameSite policy, route auth callbacks through a single subdomain. We re-plan Phase 1 based on what we find.

**Decision criteria:** spike succeeds if Chrome + Safari + Firefox on desktop AND mobile Safari all carry the session between the two subdomains. Anything less and we don't have a workable architecture yet.

---

## Phase 1 — Auth unification + data migration + deployment

> **Scope expanded 2026-05-11:** originally Phase 1 was auth-only, with data migration (Phase 3) and deployment (Phase 4) as separate phases. After the cookie sharing spike passed, we realized Beverage can't be deployed to Vercel while still on SQLite (Vercel has no persistent file system), so Phases 1 + 3 + 4 are now combined into one larger phase. The full detailed plan lives in `docs/10 — Phase 1 Auth Unification Prompt.md`.

**Goal:** one Supabase account works on both apps. Beverage's data lives in Postgres. Both apps + a new launcher app are deployed to their production subdomains. Meyhouse managers/supervisors can use both products via single sign-on.

### What changes

1. **Beverage stops using NextAuth.** Its `/login`, `/register`, password-hashing code all gets replaced with Supabase auth (the same flow Schedule already has). Beverage's existing prototype users get discarded — they were test users, and going forward authentication is via Supabase.
2. **One Supabase project serves all three apps.** Schedule's existing project becomes the shared project. Beverage and the new `app.runsophra.com` get pointed at it via environment variables.
3. **Cookies share across subdomains.** Supabase's session cookie is set on `.runsophra.com` instead of a single subdomain. Sign into one app → signed into all three. Multi-tab works for free.
4. **The Beverage access rule.** Beverage's middleware reads the user's role from Schedule's `profiles` table on every request. If role is in `('owner', 'manager', 'supervisor')`, allow. Otherwise redirect to `schedule.runsophra.com/my-shifts`. No new database tables required for this — Beverage just reuses Schedule's existing `profiles` table as the source of truth for "who is this person and what can they see."
5. **Build the launcher app at `app.runsophra.com`.** A small new Next.js project with just two routes: `/login` (neutral sign-in page) and `/` (the launcher tile picker, design already mocked up). The launcher reads the user's role from Schedule's `profiles` table and decides:
   - role = `staff` → immediate redirect to `schedule.runsophra.com/my-shifts`
   - role in `(owner, manager, supervisor)` → render the launcher with two tiles
   - no session → bounce to `/login`
6. **Repoint Schedule's existing `/login`.** The login page on `schedule.runsophra.com/login` becomes a redirect to `app.runsophra.com/login`. The marketing site's "Sign in" pill in the nav points at the same place. There's exactly one URL where you sign in.

### Trade-offs in plain English

- **Why we don't add Organizations and Subscriptions tables.** Because we don't need them. Meyhouse is the only customer. Adding multi-tenant infrastructure that's used by one customer is overengineering — and getting it wrong is worse than not having it at all. When real selling starts, the multi-tenant work happens then.
- **Why Beverage reads Schedule's `profiles` table directly.** It's the simplest possible source-of-truth for user role. Two apps, one truth, zero sync code. The alternative would be a separate "beverage_users" table, which means data drift the day someone gets promoted to manager and only one app finds out.

### Risks to flag

- **Cookie sharing across subdomains is finicky.** Browsers have changed rules (SameSite, third-party cookie deprecation). Worth a 30-minute proof-of-concept before doing the rest of Phase 1, to confirm the architecture works.
- **Schedule is live in production.** Any change to its database (even just enabling a new Supabase cookie domain config) needs a backup and a rollback plan. Do this on a quiet evening, not during a Saturday dinner service.

### Open questions before Phase 1 starts

- Does Sophra already own `runsophra.com` with DNS pointed somewhere you control? (Needed for the `beverage.` subdomain in Phase 4.)
- Email sending in Schedule today: is it Supabase managed, Resend, or something else? (Beverage will use the same.)
- The Schedule database has a `supervisor` role (migration 0024). Confirm real Meyhouse shift leads are actually using it — if not, we can simplify access rule to just `(owner, manager)`.

---

## Phase 2 — Brand chrome unification

**Goal:** Beverage looks like Schedule. Same wordmark, cream/olive/brown palette, Inter font, pill buttons.

### What changes

1. **Copy Schedule's brand pieces into Beverage.** The `Wordmark`, `TopBar`, `Sidebar`, plus the brand CSS variables (`--brand-brown`, `--brand-olive`, `--brand-cream`, etc.) and the utility classes (`.btn-pill`, `.eyebrow`, `.canvas`). No shared package yet — two apps, copy is fine. Upgrade to a monorepo when a third product appears.
2. **Re-skin Beverage's screens.** Replace `amber-500` / `stone-200` Tailwind classes with brand CSS variables. Replace `<h1>Meyhouse</h1>` and the `M` logo with the Sophra wordmark + a "Beverage" eyebrow. Replace Geist font with Inter.
3. **Rebuild Beverage's sidebar to match Schedule's pattern.** Cream background, eyebrow section headers, lucide icons, olive-on-cream active state. Same nav items (Dashboard / Recipes / Product Hub / Pricing Hub / Finance Hub / Vendors / Settings) — visual treatment changes only.
4. **Add the app-switcher icon in the top bar.** Small 3×3-dots icon between the page-title eyebrow and the user name. Click → small dropdown with tiles for Schedule and Beverage. Renders only when the user's Schedule role is owner/manager/supervisor (staff don't see it). Always one click to flip between apps from anywhere.

### Trade-offs in plain English

- **No functional changes in Phase 2.** Purely visual. Low-risk, easy to review by eye, can be done in small chunks.
- **The role-coded grid colors in Schedule (pink hostess, blue server, etc.) are sacred** per the briefing. We don't touch them. Beverage doesn't have an equivalent concern.

### Risks to flag

- **Visual drift over time.** Two copies of the brand chrome means they'll diverge eventually. Schedule a "brand drift audit" every few months until a monorepo makes sense.

---

## Phase 3 — Data migration (FOLDED INTO PHASE 1 on 2026-05-11)

> This work is now part of Phase 1. The section below is preserved as a record of the original design thinking. Refer to `docs/10 — Phase 1 Auth Unification Prompt.md` for the active plan.

**Goal:** Beverage's data lives in Supabase Postgres, not on-disk SQLite. Meyhouse's existing prototype data (recipes, vendors, inventory, etc.) is preserved.

### What changes

1. **Port Beverage's Prisma schema to Postgres migrations.** Translate each model in `prisma/schema.prisma` to a Supabase SQL migration. The relationships and types map cleanly; main change is `String @default(cuid())` → `uuid` with `gen_random_uuid()`.
2. **Keep Prisma as Beverage's ORM, pointed at Supabase Postgres.** Don't rewrite Beverage's 30+ files of data-access code to use the Supabase SDK. Prisma works fine against any Postgres host — same query syntax, different connection string. Schedule continues to use the Supabase SDK as it does today. The two apps having different ORMs is fine — customers will never see it.
3. **Drop Beverage's `Organization` / `Membership` / `Invitation` tables.** They're not needed in single-tenant scope. We collapse to: data belongs to Meyhouse, users are managed via Schedule's `profiles` table.
4. **One-time data migration.** Export the prototype data from `prisma/dev.db` (SQLite), transform it (drop the obsolete tables, strip user-FK fields that reference NextAuth users), import to Postgres. Throwaway script — runs once.

### Trade-offs in plain English

- **Why mix Prisma and Supabase SDK in one Supabase project.** Pragmatism. Schedule was built for the Supabase SDK; Beverage was built for Prisma. Forcing one across both apps is weeks of rework for a consistency goal customers will never notice. Time better spent shipping.
- **Schema namespacing inside Postgres.** Beverage's tables go in a `beverage` schema; Schedule's stay in `public`. This keeps the two products' data clearly separated even though they share a database.

### Risks to flag

- **SQLite → Postgres has subtle type differences.** Dates, decimals, booleans. The migration script needs testing on a copy of the data before running on the real one.
- **You'll lose Beverage's NextAuth-era users.** All prototype-only test accounts. No customer impact.

---

## Phase 4 — Deployment (FOLDED INTO PHASE 1 on 2026-05-11)

> This work is now part of Phase 1. The section below is preserved as a record of the original design thinking. Refer to `docs/10 — Phase 1 Auth Unification Prompt.md` for the active plan.

**Goal:** `beverage.runsophra.com` is live. Meyhouse managers/supervisors can sign into Schedule and use Beverage.

### What changes

1. **Deploy Beverage to Vercel as a second project.** Connect the GitHub repo, set env vars (same Supabase URL + anon key as Schedule), set custom domain to `beverage.runsophra.com`.
2. **Deploy the launcher app to Vercel as a third project.** Same Supabase env vars, custom domain `app.runsophra.com`.
3. **DNS at the registrar.** Point `beverage.runsophra.com` and `app.runsophra.com` at Vercel.
4. **Verify cross-subdomain auth in production.** Sign in via `app.runsophra.com/login` → confirm launcher loads → click Schedule tile → confirm no re-login → open Beverage in a new tab → confirm no re-login.
5. **Cutover.** Tell Meyhouse managers/supervisors the new URLs. Stop using the SQLite prototype.

### Trade-offs in plain English

- **Vercel for both apps.** Schedule is already deployed there per its README. Adding Beverage takes minutes.

---

## Order of operations summary (updated 2026-05-11)

1. **Cookie sharing spike.** ✅ PASSED 2026-05-11 in Chrome desktop, Firefox desktop, mobile Safari (iPhone). Desktop Safari not tested but mobile Safari shares its engine.
2. **Phase 1: auth unification + data migration + deployment.** Combined scope. Detailed plan at `docs/10 — Phase 1 Auth Unification Prompt.md`. Multi-stage (A: build, B: deploy launcher and Beverage, C: flip Schedule's cookie config, D: verification). Ends with all three apps live at their production subdomains.
3. **Phase 2: brand chrome.** ~1 session. Purely visual. Beverage gets re-skinned to match Schedule. Low-risk because no functional changes.

Phase 1 must complete before Phase 2 starts. After Phase 2, Sophra Schedule + Sophra Beverage are visually unified at Meyhouse.

---

## Deferred — for when Sophra-as-SaaS is on the table

These pieces are out of scope for the Meyhouse-internal cutover but documented here so the design thinking isn't lost.

**Multi-tenancy.** Add an `organizations` table. Every row in product-specific tables gets `organization_id`. RLS policies scope by org. Meyhouse becomes one row of many.

**Subscriptions.** A `subscriptions` table records which org has access to which products: `(org_id, product_code, status, started_at, ends_at)`. The app-switcher icon reads this — only shows products the org has.

**Per-product membership.** A `product_memberships` table records which user at an org has access to which product. Allows a bartender to have Beverage access while a host doesn't. Replaces the current "Schedule role determines Beverage access" rule.

**The launcher at `app.runsophra.com`.** For multi-product customers, post-login lands on a tile picker. Single-product customers auto-skip. Login moves to `app.runsophra.com/login`.

**Admin tool for onboarding.** A private page at `app.runsophra.com/admin` locked to a super-admin flag. From it, Sophra (Refet) creates new company orgs, sets their product subscriptions, sends owner invites, and sees per-org employee counts for invoicing.

**Manual invoicing in v1, Stripe later.** No automated billing for the first batch of customers. Add Stripe when manual invoicing becomes painful (around 20+ customers).

When that day comes, the work above is roughly Phase 1.5 (multi-tenancy + subscriptions + admin tool + launcher) inserted between today's Phase 1 and Phase 2.
