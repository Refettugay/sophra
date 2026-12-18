# runsophra.com Homepage — Code Mode Build Brief

## What we're building

The marketing homepage at `runsophra.com` (root). This is the **sales surface** of Sophra — the place where prospect restaurants learn what we are and book a demo. It is **separate from the authenticated product surfaces** (`schedule.runsophra.com`, future `ordering.`, `inventory.`, `marketing.`).

Goal of every visit: capture interest, convert to **Book a demo**.

---

## Brand context (locked, do not deviate)

Sophra is a hospitality operations group — software, services, and (later) capital for restaurant operators. Brand assets live at:
```
C:\Users\refet\OneDrive\Desktop\AI Projects\Scheduler Reader\Sophra Brand\
```

Copy these into `/public/brand/` and `/public/favicon/`:
- `source/wordmark.svg` — primary header logo
- `source/icon.svg` — transparent ring icon
- `favicon/favicon-{16,32,48}.png` + `favicon/apple-touch-icon-180.png`
- `social/profile-cream-1024.png` — OG image

Color tokens (locked):
```css
:root {
  --brand-brown:   #3D2614;
  --brand-olive:   #4A5D27;
  --brand-cream:   #F5EFE3;
  --surface:       #FBF7EE;
  --surface-dark:  #2A1A0E;
  --line:          #E5DFD2;
  --line-strong:   #D6CDB8;
  --ink:           #1A1A1A;
  --ink-muted:     #6B6358;
}
```

Typography: Inter from Google Fonts, weights 400/500. Tight letter-spacing on display headlines (`-0.02em` to `-0.025em`). Sentence case for headlines. Eyebrow labels in caps + `letter-spacing: 0.14em`.

---

## Page architecture

```
/index.html (or app/page.tsx)
├── <Header>        — cream nav bar
├── <FadeBand>      — 48px cream→white transition
├── <Hero>          — headline left + interactive Book-a-demo icon right
├── <Products>      — 4 editorial cards (Schedule live, others coming 2026)
├── <FinalCTA>      — "See your restaurant on Sophra." + icon
└── <Footer>        — dark surface, 4-column nav + bottom bar
```

Detail pages (built later but need same chrome):
```
/schedule           — Sophra Schedule detail page
/ordering           — Sophra Ordering detail page (placeholder)
/inventory          — Sophra Inventory detail page (placeholder)
/marketing          — Sophra AI Marketing detail page (placeholder)
```

External links:
- "Sign in" → `https://schedule.runsophra.com/login` (until consolidated `app.runsophra.com` exists)
- "Book a demo" → `/demo` route hosting Cal.com embed or simple form (you build a basic form; real Cal.com integration later)

---

## Design language — non-negotiable

1. **Top nav stays cream forever.** No white toggle, no opacity fade during transitions.
2. **48px cream→white fade band** sits between the nav bar and content. Implemented as:
   ```css
   .fade-band { height: 48px; background: linear-gradient(to bottom, #F5EFE3 0%, #FFFFFF 100%); }
   ```
3. **Page body below the fade band is white** (`#FFFFFF`).
4. **All buttons are pills** (`border-radius: 9999px`).
5. **Headlines** weight 500, tight tracking (`-0.02em` to `-0.025em`), sentence case. NO ALL CAPS for headlines. NO 3D text effects, NO drop shadows.
6. **Eyebrow labels** small caps + tracked: `font-size: 11px; font-weight: 500; letter-spacing: 0.14em; text-transform: uppercase; color: var(--ink-muted);` Often paired with a small horizontal hairline before them.
7. **Hairline borders only** — no harsh drop shadows.
8. **Smooth easing**: `cubic-bezier(0.4, 0, 0.2, 1)` for hovers, `cubic-bezier(0.65, 0, 0.35, 1)` for navigation transitions. 200–300ms hovers, 800–950ms big movements.

---

## 1. Header (every page)

```
[ Sophra wordmark ]   [Products] [About] [Customers]   ··· spacer ···   [ Sign in (ghost pill) ]
```

- Background: `var(--brand-cream)`, no bottom border.
- Sticky.
- Padding: `16px 24px`.
- Wordmark height: ~26px on header.
- Nav links: 12px, color `var(--brand-brown)`, hover `var(--brand-olive)`, **animated underline** on hover (1px line scaling from `transform-origin: left` over 250ms).
- Sign in: ghost pill (transparent bg, 1px brown border, brown text, hover invert).

**Important:** No "Book a demo" button in the header. The Book-a-demo CTA is the round-table icon in the hero (and Final CTA). Keeps the page minimal.

---

## 2. Hero section

Layout: 2-column grid (`1.05fr 1fr`), 30px top / 60px bottom padding, 28px horizontal.

**Left column:**
1. Eyebrow row — small horizontal line + "HOSPITALITY OPERATIONS" caps eyebrow
2. Headline (40px, weight 500, tight `-0.025em`, line-height 1.04): **"Sophra, a Hospitality Operations Group."**
3. Subhead (14px, color brown, line-height 1.6, max-width 340px): "Software, services, and capital for the modern restaurant operator. One platform. Built by operators."
4. Single button: "See products" (ghost pill — transparent, 1px brown border)

**Right column:** the **interactive Book-a-demo round-table icon** (see section 6 below).

---

## 3. Products section

```
[ Eyebrow: PRODUCTS ]
Headline: One platform. Every shift, every order, every guest.
Subhead: One sign-in unlocks the tools you've subscribed to. Built by operators in real restaurants.

[ 2×2 grid of editorial cards ]
```

Each card has:
- **Image frame** — colored tile (240px tall), `border-radius: 14px`, `transform: skewY(-1.2deg)` (Baunfire-style editorial tilt). On hover: skew straightens to `0deg`.
- **Status pill** — top-right of image: "Live" (filled olive) or "Coming 2026" (ghost, white border on dark tiles)
- **SVG mini-mockup** — illustrating the product use case (see contents below)
- **Below image:**
  - Product name (24px, weight 500, tight tracking) — e.g. "Sophra Schedule"
  - One-line description (13px brown)
  - Action link: "Open product →" (Live products) or "Notify me" (Coming products) — arrow shifts on hover for live cards

**The 4 products and their tile colors:**

| # | Product | Tile bg | Status | Description | Action |
|---|---|---|---|---|---|
| 1 | Sophra Schedule | `#F5EFE3` cream | Live | Build the schedule. Run the lineup. Own the week. | Open product → `/schedule` |
| 2 | Sophra Ordering | `#4A5D27` olive | Coming 2026 | Cut your vendor orders in half. Approve, send, track — all from one screen. | Notify me |
| 3 | Sophra Inventory | `#3D2614` brown | Coming 2026 | Track every bottle, every box, every cost. | Notify me |
| 4 | Sophra AI Marketing | `#F5EFE3` cream | Coming 2026 | Reach guests. Fill tables. Stay top of mind. | Notify me |

Tiles stay **solid colors** — do NOT add radial gradients fading to white.

**Mini-mockup contents per card** (build as inline SVG):

- **Schedule** — Mini schedule grid: dark brown header bar reading "SCHEDULE", staff names left column (Adie, Micah, Alex, Burak, Sara), 4 day columns (Mon–Thu), shift chips with role colors locked: Hostess `#F4CCCC`, Server `#CFE2F3`, Bartender `#FFD966`, SA `#FFF2CC`.
- **Ordering** — Purchase order document on cream paper: header "PURCHASE ORDER #PO-284", vendor right side ("Sysco SF · Tuesday delivery"), 5 line items with case/lb quantities and prices (12 cs House Red $480, 2 cs Olive oil $186, 24 lb Lamb shoulder $336, 40 lb Branzino $560, 8 cs Sparkling water $96), Total $1,658, olive pill "APPROVED · SHIPS TUE 6AM" at bottom. **B2B vendor procurement, NOT a customer check.**
- **Inventory** — Bottles standing in two rows (foreground full opacity, mid 0.7, far 0.5), three shelf lines, alert card on top: "PINOT NOIR · 12 left · reorder Tuesday" with olive bullet.
- **AI Marketing** — Phone in dark bezel, screen shows promo card "Tonight · Live jazz · 8pm · Tables filling fast" + cream "Reserve →" pill + footer "Sent to 1,247 guests" + small olive checkmark badge top-right of phone.

---

## 4. Click-to-spin animation (the Sophra signature interaction)

**Trigger surfaces:**
- Each product-card image-frame (4 cards)
- The Book-a-demo icon (Hero + Final CTA)
- All header nav links (Products, About, Customers, Sign in)

**Choreography (every trigger uses this exact pattern):**

```
T+0ms      User clicks
T+0–300ms  All sibling content fades to opacity:0 (300ms ease-out)
           Top nav bar STAYS cream and visible — DO NOT animate it
T+300ms    Clicked icon translates toward viewport center + scales to 1.1×
           (transform: translate(dx, dy) scale(1.1), 850ms cubic-bezier(0.65, 0, 0.35, 1))
T+300ms    Inner SVG content rotates 360° (950ms cubic-bezier(0.4, 0, 0.2, 1))
T+1300ms   Animation visually complete → router.push(destination)
```

For product card icons, dx/dy is calculated from current position to section center. Use `getBoundingClientRect()` to compute deltas, OR hardcode based on grid quadrant:
- Top-left card → translate(+165px, +135px)
- Top-right → translate(-165px, +135px)
- Bottom-left → translate(+165px, -135px)
- Bottom-right → translate(-165px, -135px)

For nav links, simpler: just fade hero content + slide+spin the Book-a-demo icon from its current position toward center, then route.

**No overlay text** ("Opening Products…" etc.) — silent transition. The motion alone signals the navigation.

**Reduced-motion fallback:** if `@media (prefers-reduced-motion: reduce)` matches, skip the spin/translate and just navigate after a 200ms fade.

---

## 5. Final CTA section (above footer)

Same 2-column layout as Hero:
- **Left**: eyebrow "GET STARTED" + headline "See your restaurant on Sophra." (38px weight 500) + subhead "Book a 20-minute walkthrough. We'll show you how Sophra fits your operation — and answer every question along the way."
- **Right**: another instance of the interactive Book-a-demo round-table icon (same SVG, same animation handler).

White background, generous vertical padding (`80px`).

---

## 6. The Book-a-demo round-table icon (the brand interaction)

This SVG appears in 3 places: Hero right column, Final CTA right column, Schedule detail page (and future product detail pages).

**Composition (viewBox 0 0 320 320):**
- Tilted base ellipse #D6CDB1 at (166, 226) rx=138 ry=36
- Lighter ellipse top of base #EFE7D0 at (160, 218) rx=135 ry=32
- 3 floating spheres (gently animated drifts, 5–7s ease-in-out infinite):
  - Olive `#4A5D27`, r=17, at (78, 78)
  - Brown `#3D2614`, r=12, at (248, 56)
  - Cream `#FFFFFF` with brown stroke, r=9, at (270, 138)
- Center icon at translate(160, 162):
  - Olive ring (no fill, stroke `#4A5D27`, stroke-width 22, r=62)
  - Inside: 3-prong fork on the left (vertical lines at x=-19, -13, -7) + knife on the right (filled blade path)

Above the icon: small label **"Book a demo →"** (13px, weight 500, brown). On hover: arrow translates 5px right, label color shifts to olive.

The whole right-column container is the click target — entire icon area is interactive, not just the label.

---

## 7. Footer

**Background:** `var(--surface-dark)` `#2A1A0E`. Text: cream (`var(--brand-cream)`).

**Top row** — 4-column grid (`1.4fr 1fr 1fr 1fr`), padding `48px 28px 26px`:
- **Column 1**: Sophra wordmark (cream-fill version) + tagline "Software, services, and capital for the modern restaurant operator. Built by operators."
- **Column 2** (Products eyebrow): Schedule, Ordering, Inventory, AI Marketing
- **Column 3** (Company eyebrow): About, Customers, Careers, Contact
- **Column 4** (Resources eyebrow): Book a demo, Sign in, Status, Help

Eyebrow labels above each column: `color: #9B9078`, caps + tracked, 10px.
Footer links: 12px, `color: #D6CDB8`, hover `color: #F5EFE3`, 3px vertical padding.

**Bottom row** (separator above: `border-top: 1px solid #4A3527`, padding-top 20px):
- Left: "© 2026 Sophra · runsophra.com" (10px, color `#9B9078`)
- Right: Privacy, Terms, Security (10px caps + tracked, footer-link styled)

**Cream wordmark for dark footer:** since the standard wordmark has brown letters that wouldn't read on dark, render the wordmark inline SVG with `fill="#F5EFE3"` overrides on the text elements. Keep the olive ring icon as-is.

---

## 8. Product detail pages (template)

Every product gets a detail page at `/{product}`. Structure:

```
[ Header — same cream nav, but with product context: ]
   [ Sophra wordmark ] | [ SCHEDULE eyebrow ]   ··· spacer ···   [ ← Back to Sophra ]   [ Sign in pill ]

[ 48px fade band ]

[ Hero (2-column, white bg) ]
   Left: eyebrow "SOPHRA SCHEDULE" + 36px headline + 14px subhead
   Right: Book-a-demo round-table icon (same as homepage hero)

[ How it works section ]
   Eyebrow "HOW IT WORKS"
   4 numbered features (01, 02, 03, 04), each row: big number (32px) + title (16px) + 1-line description, separated by hairline dividers

[ Footer — same as homepage ]
```

For Schedule specifically, the "How it works" features are:
1. **Drag staff into shifts** — Drag a name from the team panel onto any cell. Cross-location? Sophra knows. Conflicts? Flagged in real time.
2. **Color-coded by role** — Server, host, bartender, expo — every role has its own color. Read the week in three seconds, not three minutes.
3. **Publish to the team** — One click. Everyone gets their week. No texts, no spreadsheets, no missed shifts.
4. **Daily lineup, automatic** — Schedule rolls into a daily lineup with empty backup slots, time conversions, and FOH/BOH groupings.

For Ordering, Inventory, AI Marketing — build placeholder detail pages with the same structure but generic content + "Coming 2026" notice and an email-capture form ("Notify me when it ships").

---

## 9. `<head>` setup (every page)

```html
<title>Sophra — Hospitality operations group</title>
<meta name="description" content="Software, services, and capital for the modern restaurant operator.">
<meta property="og:title" content="Sophra — Hospitality operations group">
<meta property="og:description" content="Software, services, and capital for the modern restaurant operator.">
<meta property="og:image" content="/brand/og-cream-1024.png">
<meta name="theme-color" content="#F5EFE3">
<link rel="icon" type="image/png" sizes="32x32" href="/favicon/favicon-32.png">
<link rel="icon" type="image/png" sizes="16x16" href="/favicon/favicon-16.png">
<link rel="apple-touch-icon" sizes="180x180" href="/favicon/apple-touch-icon-180.png">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600&display=swap" rel="stylesheet">
```

---

## 10. Tech stack

- **Next.js (App Router)** + TypeScript + Tailwind
- Map color tokens above into `tailwind.config.js` under `theme.extend.colors` with names: `brown`, `olive`, `cream`, `surface`, `surface-dark`, `line`, `line-strong`, `ink`, `ink-muted`
- Animations via Framer Motion OR raw CSS transitions (CSS is enough for this design; Framer Motion only if it pays its weight)
- Deploy: Vercel
- DNS: `runsophra.com` apex → marketing site, `schedule.runsophra.com` stays pointed at existing schedule app

---

## 11. Hard constraints

- Top nav stays cream during ALL transitions, never fades.
- Tiles in product cards stay solid colors — no radial gradients fading to white.
- Schedule grid role colors locked (Hostess `#F4CCCC`, Server `#CFE2F3`, SA `#FFF2CC`, Bartender Core `#FFD966`, Junior `#FFE599`, Freshman `#FFEFC1`, Expo `#D9EAD3`, Stocker `#D9D9D9`).
- No Book-a-demo button in nav — only the icon in hero / Final CTA.
- Sentence case headlines, NEVER all caps headlines.
- No 3D text effects, no drop shadows on cards, no neon/glow.
- Reduced-motion users see fade transitions only, no spin/translate.

---

## 12. Build order

1. Project scaffold + Tailwind config + Inter font + favicons + global tokens
2. `<Header>` component (cream, sticky, animated underline links)
3. `<FadeBand>` component (48px cream→white)
4. `<RoundTableIcon>` component (the SVG with floating spheres + click handler hook)
5. `<Hero>` (homepage)
6. `<Products>` 2×2 grid + 4 mini-mockup SVGs
7. Universal click-spin animation hook used by all trigger surfaces
8. `<FinalCTA>` (reuses Hero layout pattern)
9. `<Footer>`
10. `/schedule` detail page (template for future product pages)
11. `/demo` route (Cal.com embed or simple lead capture form)
12. Lighthouse pass: a11y ≥ 95, perf ≥ 90, color contrast ≥ 4.5:1

---

## 13. Verification

After build, screenshot:
1. Homepage on 1920×1080 — confirm cream nav, fade band, hero, products grid, final CTA, dark footer all stack cleanly.
2. Click each product icon — verify spin + slide + others-fade choreography.
3. Click each header nav link — verify same choreography then route.
4. Click Book-a-demo icon (hero AND final CTA) — verify both trigger the same animation.
5. Hover states on every nav link, button, card — confirm smooth.
6. Mobile width 390px — single-column stack, pills wrap cleanly, animations still work.
7. `/schedule` detail page — confirms product page template works.
8. Reduced-motion media query active — no spin, just fade.
9. Lighthouse run on `/` and `/schedule`.

---

## Reference mockups (approved)

The visual targets are the mockups built and approved in chat:
- Hero v7 (cream nav stays during transitions, 48px fade band, Book-a-demo icon as right column, no nav button for demo)
- Products section (2×2 editorial grid, solid color tiles, skewY tilt, click-spin animation on each icon)
- Schedule detail page template (cream nav with sub-context "SCHEDULE" eyebrow + back link, 4 numbered features)
- Final CTA + dark footer

Brand sheet PDF for the visual system: `Sophra Brand/Sophra Brand Sheet.pdf`
