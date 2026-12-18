# Phase 2 — Sophra Chrome Unification + Beverage Brand Re-skin

> Paste this whole file at the start of a new Code Mode session. This is the second-largest task in the Sophra merge. It rolls the universal chrome pattern built in Phase 1's launcher into Schedule and Beverage, and re-skins Beverage to Sophra brand. Phase 2 must NOT start until Phase 1 is fully complete and verified (launcher live at `app.runsophra.com/`, Beverage live at `beverage.runsophra.com/`, Schedule cookie domain flipped, cross-subdomain auth confirmed working).

---

## What this task is

Three apps currently exist at runsophra.com subdomains:

- **Launcher** at `app.runsophra.com/` — built in Phase 1 with the Sophra universal chrome (icon rail + top bar) and a dashboard home page.
- **Schedule** at `schedule.runsophra.com/` — live in production for Meyhouse, still wears its current chrome (left sidebar with section nav + top bar with wordmark and Sign out).
- **Beverage** at `beverage.runsophra.com/` — deployed in Phase 1 with auth + data migration done, but still wears its old "Meyhouse" prototype skin (amber/stone palette, Geist font, M logo, its own left sidebar).

This phase makes Schedule and Beverage look like part of the same product family. After Phase 2:

1. Both apps wear the same universal Sophra chrome the launcher uses (icon rail on left + top bar with section tabs + Settings gear + user controls)
2. Both apps' mobile chrome uses the tool-switcher box + pop-down pattern (Sophra Tools group + that tool's Sections group)
3. Schedule's section nav (Schedule / Daily Lineups / Team Members / Requests / Reports) moves from sidebar to top tabs. Schedule's My View items (My Shifts / Availability / Request Time Off) collapse into a dropdown next to Reports. Settings moves to a gear icon in the top-right.
4. Beverage's amber/stone palette → Sophra cream/olive/brown. Geist font → Inter. "Meyhouse" header + M logo → Sophra wordmark. Beverage's section nav (Dashboard / Recipes / Product Hub / Pricing Hub / Finance Hub / Vendors / Settings) moves from sidebar to top tabs, with Settings going to the gear.

## What this task does NOT include

- Any change to Schedule's scheduling logic, drag-and-drop, role colors (pink hostess, blue server, gold bartender, etc.), RLS policies, database schema, or business logic. Chrome only.
- Any change to Beverage's data model, queries, Prisma schema, action handlers, or business logic. Chrome + brand only.
- Any new features. If you find yourself adding a feature, stop — that's scope creep.

## Context you must read first (in order)

1. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\docs\00 — Sophra Briefing (paste into new session).md`** — Sophra brand, products, design language.
2. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\docs\08 — Merge Plan (Schedule + Beverage).md`** — merge plan, scope decisions, end-state architecture.
3. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\docs\10 — Phase 1 Auth Unification Prompt.md`** — especially Stage A.7's chrome design section. Phase 2's chrome is a direct extension of that work.
4. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\launcher\src\components\*.tsx`** — the chrome components built for the launcher in Phase 1 (`SophraRail`, `LauncherTopBar`, `DashboardWidget`, `MobileToolSwitcher`, `MobileAvatarMenu`). These are your reference implementations. You'll copy/adapt them for Schedule and Beverage.
5. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\launcher\src\app\globals.css`** — brand tokens and chrome utilities. Schedule's globals.css is the original source; the launcher mirrors it; Beverage's globals.css needs to be rewritten to match.
6. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\scheduling\src\components\TopBar.tsx`** and **`Sidebar.tsx`**, and **`scheduling/src/app/(owner)/layout.tsx`** and **`(staff)/layout.tsx`** — Schedule's current chrome. You'll replace these.
7. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\beverage-management\src\components\layout\sidebar.tsx`** and **`mobile-nav.tsx`** and **`beverage-management/src/app/dashboard/layout.tsx`** — Beverage's current chrome. You'll replace these.
8. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\beverage-management\src\app\globals.css`** — Beverage's current styling. You'll rewrite this.

## Who I am

Refet Tugay. Non-developer. How I prefer to work:

- Plain-English explanations, no jargon dumps
- Flag risks BEFORE making a recommendation
- Ask before assuming the answer to any significant question
- Walk through Stages A → B → C → D one at a time; pause for me to confirm each stage is good before starting the next
- Schedule is in live production at Meyhouse and must not regress in functionality (chrome can change; behavior must not)

## Project context — already decided

- DNS at Cloudflare. Use grey-cloud (DNS only) for any new Vercel records.
- Vercel hosts all three apps already (set up in Phase 1).
- Cookie domain `.runsophra.com` is set in Phase 1. Cross-subdomain auth works.
- Schedule role taxonomy: `(owner, manager, supervisor, staff)`. Supervisor IS used by real Meyhouse shift leads.
- Beverage access rule (set in Phase 1): `role IN ('owner', 'manager', 'supervisor')`. Staff are redirected to Schedule.
- Mobile breakpoint: `640px` (matches Schedule's existing `sm:` breakpoint).
- Settings gear behavior: tap → navigate to the existing `/settings` page (`/dashboard/settings` for Beverage). No content change; entry point moves.
- No comms heads-up needed: only Refet and one other manager use Schedule today (full staff invites haven't been sent yet). The other manager will be told directly.

---

## End state — what works when Phase 2 is done

**On desktop (≥640px), every Sophra subdomain shows:**
- Left icon rail (56px wide): Sophra mark + Home + Schedule + Beverage + future-tools "+". The current tool's icon is active (olive background, cream text).
- Top bar (cream chrome): tool eyebrow + hairline divider + section tabs (current section highlighted with olive tint) + (Schedule only) My View dropdown trigger + (right side) Settings gear, user name + role pill, Sign out ghost pill.
- Content canvas (white) below.

**On mobile (<640px), every Sophra subdomain shows:**
- Top bar: tool-switcher box (current tool icon + caret) on the left + tool eyebrow + avatar circle on the right.
- Tap the box → pop-down hangs from it with "SOPHRA TOOLS" group (Home/Schedule/Beverage/future) and "{TOOL} SECTIONS" group below (the current tool's section list). Schedule grid stays visible behind — no backdrop dim.
- Tap the avatar → pop-down hangs from top-right with My View items (Schedule only), Settings, Sign out.

**Schedule specifically:**
- Section tabs in the top bar (owner role): Schedule (default active), Daily Lineups, Team Members, Requests, Reports — that's it. Settings → gear icon, no longer in the tab strip. My View → dropdown trigger after Reports, containing My Shifts / Availability / Request Time Off.
- Section tabs in the top bar (staff role): only "My Shifts" (the default), and the My View dropdown collapses to a single button containing My Shifts / Availability / Request Time Off.
- Section tabs in the top bar (supervisor role): same as owner.
- The schedule grid itself (drag-and-drop, role colors, location bands, week navigation, publish button, sort/filter controls) is completely untouched.

**Beverage specifically:**
- Section tabs in the top bar: Dashboard, Recipes, Product Hub, Pricing Hub, Finance Hub, Vendors — that's it. Settings → gear icon.
- All Beverage content (recipes list, pricing matrices, inventory views, vendor manager, etc.) is functionally unchanged but visually re-skinned: amber `bg-amber-500` etc. → `bg-olive` and Sophra CSS variables; stone neutrals → Sophra warm neutrals; Geist font → Inter.
- No My View dropdown in Beverage (Beverage has no personal-view concept).

---

## Stage A — Refactor chrome in Schedule

This is the biggest and most-watched stage because Schedule is the live product. Do everything on a feature branch; do NOT deploy to production until Stage A.5 verification passes.

### A.1 — Copy chrome components from launcher to Schedule

Source: `launcher/src/components/{SophraRail,LauncherTopBar,DashboardWidget,MobileToolSwitcher,MobileAvatarMenu}.tsx`

Copy these into `scheduling/src/components/`. Rename `LauncherTopBar.tsx` → `SophraTopBar.tsx` (it'll be used by all three apps, not just the launcher). Same for the others if naming is launcher-specific.

The launcher's versions are hard-coded for "Home" as the active tool and have no section tabs. Generalize:

- `SophraRail.tsx` accepts a prop `activeTool: 'home' | 'schedule' | 'beverage'`. On Schedule, set `activeTool="schedule"`. The "Home" icon links to `https://app.runsophra.com/`, "Schedule" stays on the current subdomain (active), "Beverage" links to `https://beverage.runsophra.com/`.
- `SophraTopBar.tsx` accepts props `eyebrow`, `sectionTabs` (array of `{ label, href, active }`), `myViewItems` (optional array of `{ label, href, icon }`), `userFullName`, `userRole`. Schedule passes its section tabs and My View items.
- `MobileToolSwitcher.tsx` accepts `activeTool` and `sections` (the section list to show under "SCHEDULE SECTIONS" or "BEVERAGE SECTIONS" in the pop-down).
- `MobileAvatarMenu.tsx` accepts `myViewItems` (optional). On Schedule it gets passed; on Beverage and the launcher it's empty.

### A.2 — Add `MyViewDropdown` component to Schedule

In `scheduling/src/components/MyViewDropdown.tsx`: a button styled like a `SophraTopBar` section tab with a ▾ caret. On hover/click → opens a pop-down menu below it (white background, hairline border, no shadow per Sophra brand). Items pass in as props: `{ label, href, icon }[]`.

For Schedule's owner/manager/supervisor view, the items are:
- My Shifts → `/my-shifts`
- Availability → `/availability`
- Request Time Off → `/requests/new`

This component handles both hover (desktop) and tap (mobile) — use a click handler that toggles open state; on desktop also open on mouseenter and close on mouseleave (with a small delay).

### A.3 — Refactor Schedule's `(owner)/layout.tsx`

Current state:
```tsx
<div className="flex flex-1 flex-col min-h-0">
  <TopBar role={profile.role} fullName={fullName} homeHref="/schedule" />
  <div className="flex flex-1 flex-col sm:flex-row min-h-0">
    <Sidebar role={profile.role} fullName={fullName} />
    <main className="canvas ...">{children}</main>
  </div>
</div>
```

New state:
```tsx
<div className="flex min-h-0">
  <SophraRail activeTool="schedule" />
  <div className="flex flex-1 flex-col min-h-0">
    <SophraTopBar
      eyebrow="Schedule"
      sectionTabs={[
        { label: "Schedule", href: "/schedule", active: pathname.startsWith("/schedule") },
        { label: "Daily Lineups", href: "/lineups", active: pathname.startsWith("/lineups") },
        { label: "Team Members", href: "/staff", active: pathname.startsWith("/staff") },
        { label: "Requests", href: "/requests", active: pathname === "/requests" },
        { label: "Reports", href: "/reports", active: pathname.startsWith("/reports") },
      ]}
      myViewItems={[
        { label: "My Shifts", href: "/my-shifts", icon: <CalendarCheck /> },
        { label: "Availability", href: "/availability", icon: <Clock /> },
        { label: "Request Time Off", href: "/requests/new", icon: <Send /> },
      ]}
      settingsHref="/settings"
      userFullName={fullName}
      userRole={profile.role}
    />
    <main className="canvas">{children}</main>
  </div>
</div>
```

Note: `pathname` is determined client-side; the active-tab logic might need to move into `SophraTopBar` (which becomes a client component) or use a server-side path hint passed from the layout. Pick whatever's cleaner — both work. Cleaner approach: `SophraTopBar` is a client component that uses `usePathname()`.

### A.4 — Refactor Schedule's `(staff)/layout.tsx`

Staff role doesn't get the management section tabs. Their view is just My Shifts as the default, with the My View dropdown for Availability and Request Time Off.

Options:
- (Simpler) Staff layout has just one section tab: "My Shifts" highlighted as active, plus the My View dropdown.
- (Cleaner) Staff layout omits the section tabs entirely and the eyebrow says "My Schedule" or similar.

Pick the simpler version. The dropdown still appears (with My Shifts / Availability / Request Time Off).

### A.5 — Delete old chrome files

After A.3 and A.4 are working, delete:
- `scheduling/src/components/Sidebar.tsx`
- `scheduling/src/components/TopBar.tsx`

Keep `Wordmark.tsx` and `PasswordInput.tsx` — both still used.

### A.6 — Schedule's CSS additions

In `scheduling/src/app/globals.css`, add any new utility classes the chrome components need (`.tool-rail-icon`, `.tab-active`, `.dropdown-menu`, etc.). Don't change the existing `.canvas`, `.eyebrow`, `.btn-primary` rules — those still apply.

### A.7 — Local smoke test of Schedule

Run `scheduling/` locally. Click through EVERY page as each role (owner, manager, supervisor, staff):

- `/schedule` — grid loads, drag-and-drop works, role colors correct
- `/lineups` — works
- `/staff` — team members list works
- `/requests` — requests list works
- `/reports` — reports load
- `/settings` — accessible via gear icon, content unchanged
- `/my-shifts` — accessible via My View dropdown
- `/availability` — same
- `/requests/new` — same
- `/login` redirect → confirm still 302s to `app.runsophra.com/login`
- Resize browser to 600px wide → chrome flips to mobile pattern; tool-switcher box + pop-down work; avatar pop-down works

**Pause and confirm with Refet that Stage A is good before starting Stage B.**

### A.8 — Deploy Schedule to a Vercel preview deployment

DO NOT merge to main. Push the feature branch to GitHub; Vercel will create a preview URL. Test the preview URL end-to-end (sign in via `app.runsophra.com/login`, navigate to the preview Schedule, verify everything works).

If preview passes, merge to main and deploy to production.

---

## Stage B — Refactor chrome in Beverage and re-skin

Beverage's prototype is being used by Refet only. Risk is much lower than Schedule. But the re-skin scope is much larger.

### B.1 — Copy chrome components from Schedule to Beverage

Source: `scheduling/src/components/{SophraRail,SophraTopBar,MobileToolSwitcher,MobileAvatarMenu,MyViewDropdown}.tsx`

Copy into `beverage-management/src/components/`. Same generalization as A.1, but Beverage doesn't need `MyViewDropdown` (no personal-view items). Either copy it anyway or skip; pick whichever is cleaner.

### B.2 — Rewrite Beverage's `globals.css`

Replace Beverage's current `globals.css` with a version that mirrors Schedule's brand tokens:

- All `--brand-*`, `--surface`, `--line`, `--ink*` variables
- The `.eyebrow`, `.btn-primary`, `.btn-ghost`, `.tile-card`, `.focus-olive` utility classes
- Font setup with Inter as primary

Remove any `tw-animate-css` or `next-themes` references that Beverage currently has — they're not used by the Sophra chrome.

### B.3 — Find-replace Beverage's Tailwind color classes

Beverage uses a lot of `bg-amber-{50,100,500,600}`, `text-amber-*`, `border-amber-*`, `text-stone-*`, `bg-stone-*`, `border-stone-*`. Map these:

- `amber-{500,600}` → `olive` (Sophra `--brand-olive`)
- `amber-50` → `surface` background
- `stone-50, stone-100` → `surface` or `cream`
- `stone-200, stone-300` → `line` (hairline borders)
- `stone-500, stone-600, stone-700` → `ink-muted`
- `stone-900` → `ink` or `brown`

Use Tailwind v4's CSS-variable-based color system if Beverage is on v4 already. Otherwise stick with the `[color:var(--brand-olive)]` arbitrary-value syntax.

Important: don't lose semantic distinctions. If `bg-red-50` is used for error states, keep it (the brand has `--danger` for this — use it). Same for `bg-green-50` (use `--success`).

### B.4 — Replace Beverage's font

In `beverage-management/src/app/layout.tsx`, replace the Geist font import with the Inter import (mirror Schedule's pattern). Update the body font-family.

### B.5 — Replace Beverage's "Meyhouse" header

In Beverage's current sidebar component, the brand mark is an `<h1>M</h1>` letter and the org name is shown as a tooltip. Replace with the `Wordmark.tsx` component (copy from Schedule). The eyebrow in the new SophraTopBar says "Beverage" so the wordmark in the rail is sufficient for brand presence.

### B.6 — Refactor Beverage's `dashboard/layout.tsx`

Current state uses Beverage's own `Sidebar` and `MobileNav`. Replace with `SophraRail` and `SophraTopBar` configured for Beverage:

```tsx
<div className="flex min-h-0">
  <SophraRail activeTool="beverage" />
  <div className="flex flex-1 flex-col min-h-0">
    <SophraTopBar
      eyebrow="Beverage"
      sectionTabs={[
        { label: "Dashboard", href: "/dashboard" },
        { label: "Recipes", href: "/dashboard/recipes" },
        { label: "Product Hub", href: "/dashboard/products" },
        { label: "Pricing Hub", href: "/dashboard/pricing-hub" }, // only if permitted by canSeePricingHub
        { label: "Finance Hub", href: "/dashboard/finans-lab" },
        { label: "Vendors", href: "/dashboard/vendors" },
      ]}
      settingsHref="/dashboard/settings"
      userFullName={session.userName}
      userRole={session.role}
    />
    <main className="canvas">{children}</main>
  </div>
</div>
```

Pricing Hub tab is conditionally rendered based on `canSeePricingHub()` permission helper.

### B.7 — Delete old Beverage chrome files

After B.6 is working, delete:
- `beverage-management/src/components/layout/sidebar.tsx`
- `beverage-management/src/components/layout/mobile-nav.tsx`

### B.8 — Local smoke test of Beverage

Run `beverage-management/` locally. Click through every page:

- `/dashboard` — KPI cards load
- `/dashboard/recipes` — recipe list loads, can add/edit recipes
- `/dashboard/products` — product hub works
- `/dashboard/pricing-hub` — pricing matrices load (test all sub-tabs: cocktails / homemade / food / wine BTB / wine BTG / spirits)
- `/dashboard/finans-lab` — financial reports load
- `/dashboard/vendors` — vendor manager works
- `/dashboard/settings` — accessible via gear, content unchanged
- All sub-routes for recipes, products, inventory should load
- Resize to 600px wide → mobile chrome works

**Pause and confirm with Refet that Stage B is good before starting Stage C.**

### B.9 — Deploy Beverage to a Vercel preview

Same pattern as Schedule. Preview deploy first, verify, then promote to production.

---

## Stage C — Production deploy

### C.1 — Deploy Schedule with new chrome

Merge Schedule's feature branch to main. Vercel auto-deploys. Watch the deploy logs; if any build errors, revert immediately.

### C.2 — Deploy Beverage with new chrome + re-skin

Same. Merge, deploy, watch logs.

### C.3 — Visual smoke test in production

As Refet:
- Sign in via `app.runsophra.com/login`
- Land on launcher → see the dashboard
- Click Schedule tile → see Schedule with new chrome (icon rail visible, top tabs visible, no left sidebar)
- Click the My View dropdown → confirm items show
- Click Settings gear → lands on `/settings`
- Click app-switcher icon in rail to go to Beverage → see Beverage with new chrome + Sophra brand (cream chrome, olive accent, Inter font, no more "M" logo)
- Resize browser to mobile width on both apps → tool-switcher box + pop-down work

If anything broken: revert via Vercel's "Promote previous deployment to production" button. Both apps' previous deployments are still in the Vercel history.

---

## Stage D — Mobile verification on real devices

The 640px browser-resize test is a proxy for mobile. Actually test on a phone:

- On iPhone (Safari), open `https://app.runsophra.com` → sign in → verify dashboard renders, tool-switcher box visible, pop-down works
- Navigate to Schedule on the same device → verify the schedule grid is usable (horizontal scroll if needed; this is Schedule's existing mobile behavior, no new work expected)
- Navigate to Beverage on the same device → verify the new chrome + the Beverage content
- On Android Chrome, repeat
- Test the avatar pop-down opens and closes correctly via tap
- Test that tapping outside a pop-down closes it

If any device fails, document the failure, revert if production-affecting, debug.

---

## Risks to actively mitigate

1. **Schedule's layout files (`(owner)/layout.tsx`, `(staff)/layout.tsx`) are touched.** These are critical files — every Schedule page depends on them. Local smoke test (A.7) and preview deploy (A.8) are mandatory before merging to main.

2. **The Sidebar.tsx and TopBar.tsx components are deleted.** Make sure nothing else imports them before deletion. Search the codebase: `grep -r "from .*Sidebar" scheduling/src` and `grep -r "from .*TopBar" scheduling/src`. Should only find the layout files.

3. **My View dropdown styling on desktop vs mobile.** Desktop opens on hover with a small delay; mobile opens on tap. Test BOTH modes — many UI bugs only show up on one or the other.

4. **Beverage's amber → olive find-replace can break semantic colors.** Don't blanket-replace. Read each occurrence: error states should stay red-ish (`--danger`), success states green-ish (`--success`), warning amber-ish (`--warning`). Brand amber → olive only where it was acting as the brand-accent color.

5. **`canSeePricingHub` permission may return false for some users.** When refactoring the Beverage layout, the Pricing Hub tab is conditional. Make sure it's actually conditional in the new top tabs (not always shown). Read `beverage-management/src/lib/permissions.ts` to understand the logic.

6. **Schedule's role-specific layouts.** Owner/manager/supervisor land in `(owner)`; staff lands in `(staff)`. Both layouts need the new chrome. Don't accidentally apply manager-only nav items to the staff layout (security/UX leak).

## What NOT to do

- Don't refactor any Schedule or Beverage business logic. Chrome only.
- Don't change the schedule grid, drag-and-drop, role colors, RLS, queries.
- Don't change Beverage's Prisma schema, data queries, or action handlers.
- Don't add multi-tenancy. Single-tenant scope is still locked.
- Don't add Sophra Marketing or Sophra Inventory or any other product to the icon rail. The "+" placeholder is dimmed/non-interactive.
- Don't introduce drop shadows on dropdowns, cards, or anywhere else. Hairline borders only — per Sophra brand.

## Heads-up for Refet

When Stage C goes live, you and your one other manager will see Schedule with a completely new chrome the next time you open it. Functionality is unchanged but the visual layout is different. The left sidebar is gone; section nav is at the top; Settings is now a gear icon. There's no production-staff impact since wider invites haven't been sent.

For Beverage, the change is bigger — the whole brand goes from amber/Meyhouse to olive/Sophra. You're prepared for this; nobody else uses Beverage today.

## Success criteria

Phase 2 complete when ALL of these are true:

1. Schedule and Beverage both wear the universal Sophra chrome (icon rail + top bar + Settings gear)
2. Beverage's amber/stone palette is gone; everything matches Sophra's cream/olive/brown
3. Beverage's font is Inter, not Geist
4. Mobile chrome works on real iPhone Safari and Android Chrome
5. All Schedule functionality verified unchanged (grid, drag-and-drop, role colors, requests, lineups, reports, settings)
6. All Beverage functionality verified unchanged (recipes, pricing, inventory, vendors, finance lab)
7. Stages A → B → C → D all completed with checkpoint pauses
8. No drop shadows anywhere. No off-brand colors.

## After this phase

The Sophra merge is functionally complete. Remaining work (deferred from earlier):

- Marketing product pages at `runsophra.com/schedule` and `runsophra.com/beverage` — not blocking, do whenever.
- The full SaaS layer (multi-tenancy, subscriptions, admin tool, billing) — when ready to sell to outside restaurants.
- Future Sophra products (Ordering, Inventory, AI Marketing) — when scoped.

---

## Suggested task tracking for this session

Read the 8 context files. Then create tasks mirroring the stages:

1. A.1: Copy chrome components launcher → Schedule
2. A.2: MyViewDropdown component
3. A.3: Schedule (owner) layout refactor
4. A.4: Schedule (staff) layout refactor
5. A.5: Delete old Schedule chrome files
6. A.6: Schedule CSS additions
7. A.7: Local smoke test of Schedule
8. (Pause for Refet)
9. A.8: Schedule preview deploy + verify
10. B.1: Copy chrome components Schedule → Beverage
11. B.2: Beverage globals.css rewrite
12. B.3: Beverage color class find-replace
13. B.4: Beverage Inter font
14. B.5: Beverage wordmark
15. B.6: Beverage dashboard layout refactor
16. B.7: Delete old Beverage chrome files
17. B.8: Local smoke test of Beverage
18. (Pause for Refet)
19. B.9: Beverage preview deploy + verify
20. C.1: Schedule production deploy
21. C.2: Beverage production deploy
22. C.3: Production smoke test
23. (Pause for Refet)
24. D: Real-device mobile verification

**Start by reading the 8 context files, then come back to me with any questions before beginning Stage A.1. Don't proceed past each Stage's end until I confirm it's good.**
