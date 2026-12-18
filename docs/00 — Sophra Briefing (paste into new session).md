# Sophra — Project Briefing

Paste this whole file at the start of a new Code Mode (or Claude) session so it has full context without prior history.

---

## Who I am

Refet Tugay. Owner-operator of **Meyhouse Restaurant & Jazz Club** (Palo Alto + Sunnyvale, plus a Meze Kebab location). I'm building **Sophra** as a hospitality operations group. Every tool we build gets battle-tested in my own restaurants before it goes to market.

## What Sophra is

A **hospitality operations group** — software, services, and (later) capital for restaurant operators. Not a single SaaS product; a multi-product umbrella brand.

## Roadmap

**Live today:**
- **Sophra Schedule** — staff scheduling for restaurants. Lives at `schedule.runsophra.com/schedule`. Already in production.

**Coming 2026:**
- **Sophra Ordering** — vendor purchase orders / B2B procurement (NOT customer ordering — manager → vendor)
- **Sophra Inventory** — stock & cost tracking
- **Sophra AI Marketing** — automated guest marketing for restaurants

**Long-term vision:**
- Restaurant consulting services
- Investment / capital arm for restaurants

## Business model — important for any UI/UX work

- All Sophra products are **paid B2B SaaS**, not free / not public access
- **Two user types per customer restaurant:**
  - **Owner / Manager** — full admin view of all subscribed tools
  - **Staff** — limited view, only their shifts / their tasks
- **Authentication required** for any product surface; the marketing site (`runsophra.com` root) is the only public-facing surface
- One sign-in, multiple products. Customer sees only the tools they've subscribed to.

## Domain architecture

```
runsophra.com (root)              ← marketing / sales site (Clay-inspired minimalist)
schedule.runsophra.com            ← live scheduling product (data-heavy SaaS UI)
ordering.runsophra.com            ← future
inventory.runsophra.com           ← future
marketing.runsophra.com           ← future
app.runsophra.com (planned)       ← unified sign-in, routes to subscribed tools
```

The marketing site (root) and the product apps have **shared brand chrome** (same wordmark, same colors, same typography) but **different design density**:
- Marketing = editorial, big type, lots of whitespace, minimal decoration (Clay vibe)
- Product apps = data-dense, productivity-tool feel (Linear / Cal.com / Notion vibe)

## Brand identity (locked, do not deviate)

**Colors:**
```
--brand-brown   #3D2614   primary text, wordmark letters s/p/h/r/a
--brand-olive   #4A5D27   primary CTA, brand accent, the icon
--brand-cream   #F5EFE3   chrome background, brand surface
--surface       #FBF7EE   cards, panels (slightly lighter than cream)
--surface-dark  #2A1A0E   dark sections (footer)
--line          #E5DFD2   borders, dividers
--ink           #1A1A1A   body text
--ink-muted     #6B6358   secondary text (warm gray, not pure)
```

**Wordmark:** lowercase **sophra** with the letter **o REPLACED by an icon** — an olive ring containing a vertical fork (3 prongs) + knife (blade). The ring is `#4A5D27`. The other letters s, p, h, r, a are `#3D2614`. The wordmark is in Inter weight 500 with tight letter-spacing (`-3` tracking).

**Etymology:** Sophra comes from Turkish *sofra* — the round table where everyone gathers. The icon = a place setting (fork + knife) on a table.

**Typography stack:**
```
font-family: "Inter", "Poppins", system-ui, -apple-system, sans-serif;
weights: 400 (body), 500 (headings, emphasis); never 700
letter-spacing on display headlines: -0.02em to -0.025em
sentence case for headlines (NEVER all caps)
eyebrow labels: 11px, weight 500, letter-spacing 0.14em, uppercase, color --ink-muted
```

**Brand assets folder:** `C:\Users\refet\OneDrive\Desktop\AI Projects\Scheduler Reader\Sophra Brand\`
```
source/wordmark.svg              vector wordmark
source/icon.svg                  vector icon (transparent)
source/icon-on-{cream,dark,olive}.svg
logo/wordmark-{320,640,960,1280,1920}.png
icon/transparent/icon-{16..1024}.png
icon/on-cream/, on-dark/, on-olive/
favicon/favicon-{16,32,48}.png + apple-touch-icon-180.png
social/profile-{cream,dark,olive}-1024.png
Sophra Brand Sheet.pdf           one-page visual reference
```

## Design language — the cross-surface rules

These apply to BOTH the marketing site and product apps:

1. **All buttons are pills** (`border-radius: 9999px`)
2. **Eyebrow labels** caps + tracked, paired with a small horizontal hairline before them
3. **Hairline borders only** — no drop shadows, no 3D effects, no neon/glow
4. **Smooth easing** `cubic-bezier(0.4, 0, 0.2, 1)` for hovers (200–300ms), `cubic-bezier(0.65, 0, 0.35, 1)` for big movements (800–950ms)
5. **Sentence case** for headlines, never ALL CAPS
6. **Tight tracking** on display type, generous line-height on body

## Surface architecture (product apps)

Three-tier tonal regions:
- **Cream chrome** — top bar + sidebar = `var(--brand-cream)`. The brand identity layer.
- **White canvas** — main work area = `#FFFFFF`. Where data lives.
- **Cream group bands** inside data tables — separator bands of brand warmth

The white canvas has `border-top-left-radius: 12px` where it meets the cream sidebar, like a panel "tucked under" the chrome.

## Surface architecture (marketing site)

- **Cream nav bar** stays cream during ALL transitions (never fades, never turns white)
- **48px cream→white fade band** below the nav
- **White body** below the fade
- **Dark surface footer** (`#2A1A0E`) with cream text

## The signature interaction — Book-a-demo round-table icon

Every public-facing page uses an interactive SVG icon as the demo CTA:
- Tilted ellipse base (the round table / sofra)
- Olive ring with fork + knife inside (scaled-up version of the brand mark icon)
- 3 floating spheres (olive, brown, cream) gently drifting on `5–7s ease-in-out infinite`

**Click choreography (universal — same animation for every nav link, every product card icon, every Book-a-demo icon):**
1. T+0: All sibling content fades to opacity 0 over 300ms
2. T+0: Top cream nav bar STAYS visible, never fades
3. T+300ms: Clicked icon translates toward viewport center + scales 1.1×
4. T+300ms: Inner SVG content (the ring + fork + knife) rotates 360° over 950ms
5. T+1300ms: Animation visually complete → `router.push(destination)`
6. **No overlay text** — silent transition

Reduced-motion fallback: skip spin/translate, fade only.

## Schedule app — current state and roadmap

The schedule product at `schedule.runsophra.com/schedule` already runs in production for my restaurants. Three improvement passes are queued:

1. **Pass 1 — Sophra brand re-skin** (apply colors, font, logo to existing app)
2. **Pass 2 — Compact top toolbar** (toolbar was too tall, eating vertical space)
3. **Pass 3 — Refined design language** (Clay-inspired typography, pill CTAs, three-tier surface architecture)

**Critical preservation rules for the schedule app:**
- The schedule grid has **role-coded cell colors** that carry operational meaning. NEVER touch these:
  - Hostess `#F4CCCC` (pink)
  - Server `#CFE2F3` (light blue)
  - Server Assistant `#FFF2CC` (light yellow)
  - Bartender Core `#FFD966` (gold)
  - Junior Bartender `#FFE599` (lighter gold)
  - Freshman `#FFEFC1` (very light gold)
  - Expo `#D9EAD3` (light green)
  - Stocker `#D9D9D9` (gray)
- All click handlers, drag-and-drop, week nav, sort, filter, publish flow — preserve exactly
- Visual changes only — no functional changes

Tech stack of the schedule app: needs to be discovered (probably Next.js or similar React framework — Code Mode should investigate first before changing anything).

## Marketing site (homepage)

The homepage at `runsophra.com` is the sales surface. Goal: convert prospect restaurants to **Book a demo**.

**Page structure:**
1. Header (cream, sticky, no Book-a-demo button)
2. 48px fade band
3. Hero (left: eyebrow + 40px headline "Sophra, a Hospitality Operations Group." + subhead + ghost "See products" pill / right: interactive Book-a-demo round-table icon)
4. Products section (2×2 editorial grid: Schedule live + 3 coming 2026)
5. Final CTA ("See your restaurant on Sophra." + same Book-a-demo icon)
6. Footer (dark surface, 4 columns)

**Product detail pages** (`/schedule`, `/ordering`, `/inventory`, `/marketing`) all use the same template:
- Cream nav with sub-context eyebrow + "← Back to Sophra" link
- Hero with product-specific value prop
- "How it works" section: 4 numbered features (01, 02, 03, 04)
- Same dark footer

**Sign in:** ghost pill in nav → routes to `schedule.runsophra.com/login` (until consolidated `app.runsophra.com` exists)

**Book a demo:** the round-table icon → routes to `/demo` (Cal.com embed or simple lead-capture form)

## Design references

- **Clay** (clay.global) — minimalist agency portfolio site, big editorial typography, pill CTAs in corner. Inspiration for the marketing site's tonal restraint.
- **Baunfire** (baunfire.com) — editorial product cards with skewed/tilted compositions, brand-tinted backgrounds. Inspiration for the products grid feel.
- **NOT references for product app UI** — for `schedule.runsophra.com` and future product surfaces, the references are Linear, Cal.com, Notion (data-density tools, not agency portfolios).

## Code Mode prompts already written (in order of execution)

All in `C:\Users\refet\OneDrive\Desktop\AI Projects\Scheduler Reader\Sophra Brand\`:

1. **`02 — Schedule App Re-skin Prompt.md`** — apply Sophra colors/font/logo to existing schedule app (preserves role colors and all functionality)
2. **`03 — Compact Schedule Top Toolbar Prompt.md`** — tighten the top toolbar from 5 rows to 2-3 rows
3. **`04 — Refined Design Language Prompt.md`** — three-tier surface architecture (cream chrome + white canvas), pill CTAs, eyebrow caps, Clay-inspired typography
4. **`05 — Homepage runsophra.com Prompt.md`** — full marketing site build (homepage + product detail pages + Book-a-demo icon + universal click animation)

The brand sheet PDF (`Sophra Brand Sheet.pdf` in same folder) is the one-page visual reference for the brand system.

## What I'm doing in this new session

I'll tell you which prompt I want to work on (likely starting with `02` for the schedule app re-skin, then `03`, `04`, then `05` for the homepage). I expect Code Mode to:
1. Find the relevant repo on my computer (probably under Documents/, Desktop/, or GitHub/ folders) — schedule app and homepage may live in separate repos
2. Investigate the tech stack before making changes
3. Show me a report of what it found before touching anything
4. Make changes in small focused commits with screenshots

If you (the new session) need clarifying answers, ask before guessing.

---

## TL;DR for the impatient

> **Sophra** is a multi-product hospitality operations group. The brand is warm-restrained: brown `#3D2614`, olive `#4A5D27`, cream `#F5EFE3`, Inter typography, lowercase wordmark with an olive ring icon (fork + knife) replacing the letter o. Currently only **Sophra Schedule** is live; **Ordering, Inventory, AI Marketing** are coming 2026, with **consulting + investment** longer-term. Everything is **paid B2B SaaS** with auth-gated product surfaces. The marketing site at **runsophra.com** is Clay-inspired minimalist with a signature **interactive Book-a-demo icon** that triggers a universal click-spin animation across the whole site. Brand assets and four sequenced Code Mode prompts live in `Sophra Brand/`.
