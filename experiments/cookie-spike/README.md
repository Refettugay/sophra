# Cookie Sharing Spike

A throwaway pair of test deployments to confirm that a Supabase session cookie scoped to `.runsophra.com` actually carries between two subdomains in real browsers.

This is the single biggest unknown in the Sophra merge plan. Until this works, Phase 1 can't proceed safely.

## What it does

One tiny Next.js app, deployed twice on Vercel with different env vars:

- `spike-a.runsophra.com` — pink/coral background, shows "Spike A"
- `spike-b.runsophra.com` — blue background, shows "Spike B"

Both connect to the same throwaway Supabase project. Both configure their Supabase session cookie with `domain: .runsophra.com` (the key thing being tested).

**The test:** Sign in on Spike A → open Spike B in a new tab → if Spike B already shows you signed in (without re-asking), cookie sharing works. If Spike B says "Not signed in," cookie sharing failed.

Run the test in Chrome, Safari, Firefox, and mobile Safari. All four must pass.

---

## Deployment steps (~30–45 min)

Walk through these in order. If anything's unclear, ask in the next chat session.

### Step 1 — Create a throwaway Supabase project

A SEPARATE project from Schedule's, so the spike can't touch Meyhouse data.

1. Go to https://supabase.com → New Project
2. Name it `cookie-spike`
3. Region: anywhere
4. Database password: anything
5. Wait ~2 minutes for provisioning

### Step 2 — Create one test user

1. In the new project's dashboard: **Authentication → Users → "Add user" → "Create new user"**
2. Email: anything (e.g., `spike-test@example.com`)
3. Password: anything you'll remember for the next 30 minutes
4. **Check "Auto Confirm User"** — important
5. Click "Create user"

### Step 3 — Copy your project credentials

1. **Project Settings → API**
2. Copy these two values somewhere temporary:
   - Project URL
   - `anon` `public` key

### Step 4 — Push this folder to GitHub

You need the `cookie-spike` folder in a GitHub repo so Vercel can deploy it. Three ways:

- **Easiest if you have GitHub Desktop:** File → Add Local Repository → point at this folder → Publish (private repo)
- **Via web upload:** Create a new private repo at github.com/new → upload the folder contents
- **Via terminal:** if you know `git`, you know what to do

If you're unsure which to use, ask in the next chat session and we'll do it together.

### Step 5 — Deploy "spike-a" on Vercel

1. Vercel → "Add New" → "Project" → Import the `cookie-spike` GitHub repo
2. Project Name: `cookie-spike-a`
3. **Environment Variables** — add these 5:

   ```
   NEXT_PUBLIC_SUPABASE_URL        = <Project URL from Step 3>
   NEXT_PUBLIC_SUPABASE_ANON_KEY   = <anon key from Step 3>
   NEXT_PUBLIC_COOKIE_DOMAIN       = .runsophra.com
   NEXT_PUBLIC_SPIKE_LABEL         = A
   NEXT_PUBLIC_OTHER_SPIKE_URL     = https://spike-b.runsophra.com
   ```

   ⚠️ The cookie domain MUST start with a dot. `.runsophra.com` not `runsophra.com`.

4. Click "Deploy"
5. After it deploys: **Project Settings → Domains → Add `spike-a.runsophra.com`**
6. Vercel will show you a CNAME record to add to your DNS provider — keep this tab open

### Step 6 — Deploy "spike-b" on Vercel

Same as Step 5 but with these changes:

- Project Name: `cookie-spike-b`
- `NEXT_PUBLIC_SPIKE_LABEL` = `B`
- `NEXT_PUBLIC_OTHER_SPIKE_URL` = `https://spike-a.runsophra.com`
- Domain: `spike-b.runsophra.com`

### Step 7 — Add the two DNS records

At whatever DNS provider runs `runsophra.com`:

1. Add a CNAME record: name = `spike-a`, target = whatever Vercel showed in Step 5
2. Add a CNAME record: name = `spike-b`, target = whatever Vercel showed in Step 6

Wait 5–15 minutes for DNS to propagate and SSL certificates to issue. Vercel will tick a green checkmark when each domain is ready.

### Step 8 — Run the test (Chrome desktop)

1. Open `https://spike-a.runsophra.com` → page loads with PINK background, "This is spike A," shows "Not signed in"
2. Click "Sign in here" → enter your test user email + password → click "Sign in"
3. You're back on spike A with a GREEN "Signed in as ..." banner
4. Click "Open other spike"
5. You land on spike B (BLUE background, "This is spike B")

**The decision:**
- ✅ Spike B shows a GREEN "Signed in as ..." banner with the same email — **PASS for Chrome**
- ❌ Spike B shows a RED "Not signed in" banner — **FAIL for Chrome**

### Step 9 — Repeat in Safari, Firefox, mobile Safari

Same flow, each browser must pass. Mobile Safari is especially worth testing — its cookie rules are the strictest.

For mobile: open `https://spike-a.runsophra.com` on your iPhone, sign in, then tap the "Open other spike" link.

### Step 10 — Report back

Take a screenshot from each browser showing Spike B's signed-in/out state after signing in on Spike A. Bring them to the next chat session.

Outcome:
- All 4 pass → **proceed to Phase 1**
- Any fail → we investigate. Common failures and fixes are documented below.

---

## If the spike fails

Common reasons and what to try:

| Symptom | Likely cause | Try |
|---|---|---|
| Spike B says "Not signed in" in all browsers | Cookie domain config not taking effect | Check Vercel env vars match exactly. Note leading dot. Redeploy. |
| Works in Chrome, fails in Safari | Safari's strict third-party cookie policy | Confirm both subdomains use HTTPS (Vercel does this automatically). Confirm `sameSite: lax` in code. |
| Works in desktop, fails in mobile Safari | iOS's even stricter ITP (Intelligent Tracking Prevention) | May need to add an iframe trick on the first subdomain to "warm up" the cookie. Investigate further. |
| "Signed in" on spike A flips to "Not signed in" after page reload | The cookie isn't being set with the shared domain — middleware override isn't kicking in | Debug `src/lib/supabase/middleware.ts`. The `setAll` callback should be overriding `domain` on every cookie. |

If results are mixed, bring the details to the next session. We can iterate the code or pivot the architecture.

---

## Cleanup after the spike

Once we've confirmed pass/fail and decided next steps:

1. Vercel: delete both `cookie-spike-a` and `cookie-spike-b` projects (Project Settings → General → Delete Project)
2. DNS: remove the two CNAME records (`spike-a` and `spike-b`)
3. Supabase: delete the `cookie-spike` project (Project Settings → General → Delete Project)
4. GitHub: optional, delete the `cookie-spike` repo

This whole spike is designed to leave no trace.
