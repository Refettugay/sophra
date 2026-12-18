# Cookie Spike Deployment — Code Mode Prompt

> Paste this whole file at the start of a new Code Mode (or Claude) session. Gives Code Mode the context it needs to deploy and test the cookie sharing spike.

---

## What this task is

In the previous planning session (Cowork mode), I built a tiny Next.js app at `C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\cookie-spike\`. It needs to be deployed TWICE on Vercel under two different subdomains (`spike-a.runsophra.com` and `spike-b.runsophra.com`), with different env vars, then tested in four browsers to confirm that a Supabase session cookie scoped to `.runsophra.com` actually carries between subdomains.

**This is the single biggest unknown in the Sophra merge plan.** Phase 1 of the merge can't proceed safely until this works. The code is already written; your job is to help me deploy and run the test.

## Context you should read first (in order)

1. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\docs\00 — Sophra Briefing (paste into new session).md`** — full Sophra project context: brand, products, business model, who I am.
2. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\docs\08 — Merge Plan (Schedule + Beverage).md`** — current phased plan. Read at least the "Pre-Phase 1 — Cookie sharing spike" section and the "Scope (decided May 2026)" section.
3. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\cookie-spike\README.md`** — the spike's own README with the 10-step deployment procedure. This is your script.
4. **`C:\Users\refet\OneDrive\Desktop\AI Projects\Sophra\cookie-spike\src\lib\supabase\middleware.ts`** — the actual cookie-domain override logic that the spike is testing. Worth a look so you understand what could go wrong.

## Who I am

Refet Tugay. Owner-operator of Meyhouse Restaurant. Building Sophra. Self-identifies as not a developer — I built the Schedule app with Code Mode previously and want to continue that pattern.

How I prefer to work:
- Plain-English explanations, no jargon dumps
- Flag risks BEFORE recommending
- Ask before assuming the answer to any significant question
- Smooth + additive + reversible changes (the live Schedule app at `schedule.runsophra.com` must not be disrupted)

## What I need from you

Walk me through the README at `cookie-spike/README.md` **one step at a time**. Don't dump all 10 steps on me at once. For each step:

1. Tell me concretely what to click / type
2. Wait for me to confirm done before moving on
3. If I report a problem, debug with me before continuing

## Project-specific facts you should know going in

- **DNS for `runsophra.com` lives at Cloudflare.** When adding the two CNAME records in Step 7 of the README, use **"DNS only" mode (grey cloud, NOT proxied/orange)**. Cloudflare's proxy mode breaks Vercel's automatic SSL cert issuance.
- **Vercel account:** I already have one — `schedule.runsophra.com` is deployed there. Same account.
- **GitHub:** I may need hand-holding on the push step. If I don't have GitHub Desktop installed, walk me through installing it before trying the push.
- **Supabase:** the spike uses a SEPARATE throwaway project, NOT Schedule's existing Supabase project. Confirm I create a fresh one in Step 1.
- **Test user:** one throwaway test account, created in the Supabase dashboard under Auth → Users → Add user (with "Auto Confirm User" checked). No need for a real human's credentials.

## Success criteria

The spike passes if, after signing in on `spike-a.runsophra.com`, opening `spike-b.runsophra.com` in a new tab shows me already signed in (no re-login prompt) — in **Chrome desktop, Safari desktop, Firefox desktop, AND mobile Safari (iPhone)**. All four must pass.

If any browser fails: stop, document the failure (which browser, what I saw on Spike B, what was in browser dev tools cookies tab), and we'll bring the result back to the next Cowork planning session for re-architecture. Don't improvise fixes in this session.

## What NOT to do

- Don't touch the Schedule app's deployment, Supabase project, database, or DNS records
- Don't deploy to any Sophra subdomain other than `spike-a.runsophra.com` and `spike-b.runsophra.com`
- Don't modify any file in `scheduling/` or `beverage-management/` during this task
- Don't put real customer data anywhere — the spike test user is throwaway

## After the spike passes

Run the cleanup section at the end of the README (delete the two Vercel projects, the two DNS records, the Supabase project, optionally the GitHub repo). Then I'll come back to Cowork to kick off Phase 1 (auth unification) with a separate Code Mode prompt for that phase's work.

## If the spike fails

Don't tweak the architecture in this session. Capture:
1. Which browser(s) failed
2. What Spike B showed (the exact red/green banner text)
3. What's in dev tools Application → Cookies on each domain after the failure
4. Any error messages in browser console

Bring that back to the next Cowork planning session — we'll diagnose and re-plan from there.

---

**Start by reading the three context docs above, then begin Step 1 of the spike README. Don't proceed to Step 2 until I confirm Step 1 is done.**
