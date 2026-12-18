# Schedule App Re-skin — Code Mode Brief

## What I need

Re-skin the existing scheduling app at **https://schedule.runsophra.com/schedule** so it looks like a Sophra product instead of an unbranded tool. The app already works — do not change behavior, routes, data, or any business logic. This is a **visual-only** pass: colors, typography, the logo in the header, and small surface-level polish.

---

## Step 0 — Before you write any code

Do these checks first and report what you found before making changes:

1. **Find the repo.** I haven't pushed it to GitHub yet. The code lives on this computer, most likely under one of:
   - `C:\Users\refet\OneDrive\Documents\` (subfolders)
   - `C:\Users\refet\OneDrive\Desktop\` (subfolders)
   - `C:\Users\refet\Documents\GitHub\`
   - `C:\Users\refet\source\` or `C:\Users\refet\projects\`
   
   Look for a folder containing `package.json`, `requirements.txt`, `pyproject.toml`, or any file that mentions "schedule" or "sophra". If you can't find it, stop and ask me where it is — don't guess.

2. **Identify the tech stack.** Once you find the repo, read `package.json` / `requirements.txt` / `Gemfile` / etc. and tell me:
   - Frontend framework (React, Next.js, Vue, plain HTML, Django templates, Flask + Jinja, etc.)
   - CSS approach (Tailwind, plain CSS, CSS modules, styled-components, Bootstrap, MUI, etc.)
   - Whether there's a central theme/tokens file (look for `tailwind.config.*`, `theme.css`, `variables.css`, `_tokens.scss`, a `theme/` folder, or any file with hex colors centralized)

3. **Map the existing color usage.** Grep the codebase for hex colors and CSS variable definitions. Make a short list of the *current* primary colors and where they're used (header bg, button bg, link color, body text, etc.). I need to see this before you change anything.

**STOP after step 0** and show me the report. Don't proceed to changes until I confirm.

---

## Step 1 — Add brand assets

After I confirm the report, copy these files from
`C:\Users\refet\OneDrive\Desktop\AI Projects\Scheduler Reader\Sophra Brand\`
into the project's static asset directory (`public/`, `static/`, `assets/`, whatever the framework uses):

| Source | Destination filename |
|---|---|
| `source/wordmark.svg` | `wordmark.svg` (use this for the header logo) |
| `source/icon.svg` | `icon.svg` |
| `favicon/favicon-16.png` | `favicon-16.png` |
| `favicon/favicon-32.png` | `favicon-32.png` |
| `favicon/favicon-48.png` | `favicon-48.png` |
| `favicon/apple-touch-icon-180.png` | `apple-touch-icon-180.png` |

Update the HTML `<head>` (or framework equivalent — `_document.tsx`, `index.html`, base template, etc.) to wire up favicons:

```html
<link rel="icon" type="image/png" sizes="32x32" href="/favicon-32.png">
<link rel="icon" type="image/png" sizes="16x16" href="/favicon-16.png">
<link rel="apple-touch-icon" sizes="180x180" href="/apple-touch-icon-180.png">
<meta name="theme-color" content="#F5EFE3">
<title>Sophra Schedule</title>
```

---

## Step 2 — Define the Sophra color tokens

Add these tokens in the project's central place (Tailwind config, CSS variables file, theme module — wherever colors currently live):

```css
:root {
  /* Sophra brand */
  --brand-brown:   #3D2614;   /* Headings, primary text on light */
  --brand-olive:   #4A5D27;   /* Primary CTA, links, brand accent */
  --brand-cream:   #F5EFE3;   /* Page background */

  /* Surfaces & neutrals (warm-tinted, not pure gray) */
  --surface:       #FBF7EE;   /* Cards, panels — slightly lighter than cream */
  --surface-dark:  #2A1A0E;   /* Optional dark sections */
  --line:          #E5DFD2;   /* Borders, dividers */
  --ink:           #1A1A1A;   /* Body text */
  --ink-muted:     #6B6358;   /* Secondary text */

  /* Semantic — keep the same hue family */
  --success:       #4A5D27;
  --warning:       #B8842A;
  --danger:        #8B2A2A;
}
```

If the project uses Tailwind, add the same colors under `theme.extend.colors` with names: `brown`, `olive`, `cream`, `surface`, `surface-dark`, `line`, `ink`, `ink-muted`.

---

## Step 3 — Apply the tokens (color migration)

Walk through the codebase and replace existing colors with Sophra tokens following this mapping:

| Current usage | Replace with |
|---|---|
| Page / app background (often white or `#fff` or `#f9fafb` etc.) | `var(--brand-cream)` |
| Card / panel background | `var(--surface)` |
| Body text | `var(--ink)` |
| Headings (h1–h3) | `var(--brand-brown)` |
| Secondary / muted text | `var(--ink-muted)` |
| Primary button background | `var(--brand-olive)` |
| Primary button text | `var(--brand-cream)` |
| Secondary / ghost button | `var(--brand-brown)` text + `var(--brand-brown)` border |
| Links | `var(--brand-olive)` |
| Borders / dividers / table lines | `var(--line)` |
| Existing blue/indigo "primary" accents | `var(--brand-olive)` |

### CRITICAL — DO NOT TOUCH

The schedule grid has **role-coded cell colors** that carry operational meaning:

- Hostess: `#F4CCCC` (pink)
- Server: `#CFE2F3` (light blue)
- Server Assistant (SA): `#FFF2CC` (light yellow)
- Bartender Core: `#FFD966` (gold)
- Junior Bartender: `#FFE599` (lighter gold)
- Freshman: `#FFEFC1` (very light gold)
- Expo: `#D9EAD3` (light green)
- Stocker: `#D9D9D9` (gray)

**These role colors MUST stay exactly as they are.** They appear in the schedule grid, lineup views, and possibly legends. Do not migrate them, do not "harmonize" them with the Sophra palette, do not shift their hue. Treat them as data, not as theme.

If you see any other operational/status colors (e.g., shift-status badges, conflict indicators, day-of-week highlights), leave them alone too. When in doubt, ask before changing.

---

## Step 4 — Header / top bar with the Sophra logo

Find the existing header component (likely `Header`, `Navbar`, `TopBar`, `AppShell`, or in a layout file). Modifications:

1. **Logo top-left.** Insert the Sophra wordmark as the first child of the header, linked to `/` (or the app root):
   ```html
   <a href="/" class="logo" aria-label="Sophra Schedule home">
     <img src="/wordmark.svg" alt="Sophra" />
   </a>
   ```
   Style:
   ```css
   .logo img {
     display: block;
     height: 28px;       /* visual height — wordmark scales to ~92px wide */
     width: auto;
   }
   ```
   Clear-space: leave at least 24px of empty space on all sides of the logo. Don't crowd it with the page title or nav links.

2. **Header background:** `var(--brand-cream)` with a 1px bottom border `var(--line)`. If the header is sticky or has a backdrop blur, keep that — just retint.

3. **Header text / nav links:** `var(--brand-brown)`, hover `var(--brand-olive)`. Active link gets an `var(--brand-olive)` underline or left-border, your call — pick whichever matches the existing pattern.

4. **If there's a "Sign out" or user menu button**, restyle it as a ghost button (transparent bg, brown border, brown text).

5. **Page title** (if it's currently shown in the header next to the logo, like "Schedule"): keep it, but use weight 500, color `var(--brand-brown)`, and put a thin vertical divider (`1px solid var(--line)`, height 20px) between the logo and the title.

---

## Step 5 — Typography

Load Inter from Google Fonts in the `<head>` (or framework equivalent):

```html
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&display=swap" rel="stylesheet">
```

Update the global font stack:

```css
body, html {
  font-family: "Inter", "Poppins", system-ui, -apple-system, sans-serif;
}
```

Don't bulk-resize all the headings — the existing layout depends on current sizes. Just swap the family. If a heading currently uses `font-weight: 700`, drop it to `500` (Inter looks heavy at 700 in the brand context). Headings should not be ALL CAPS — sentence case only. Small labels/captions can stay uppercase if they already are.

---

## Step 6 — Buttons, inputs, cards (component pass)

Visit each of these and apply the tokens. Don't change layout, padding, or border-radius unless the existing values look obviously wrong:

- **Primary buttons:** `bg-olive` + `text-cream`. Hover: darken the olive by ~8% (`#3D4D20`).
- **Secondary buttons:** transparent bg, `border-brown` 1px, `text-brown`. Hover: invert (brown bg, cream text).
- **Inputs:** `border-line` 1px, `bg-surface`, `text-ink`. Focus: `border-olive`, no harsh blue ring (replace any `outline: blue` or `ring-blue` with `ring-olive`).
- **Cards / panels:** `bg-surface`, `border-line` 1px, radius unchanged. Replace any heavy gray drop shadows with `box-shadow: 0 1px 2px rgba(61, 38, 20, 0.06), 0 4px 12px rgba(61, 38, 20, 0.04)` — brown-tinted, soft.
- **Tables:** header row `bg-cream`, `text-brown`, weight 500. Row borders `var(--line)`. Hover row: `bg-surface`.
- **Modals / overlays:** backdrop `rgba(61, 38, 20, 0.4)` (warm brown veil instead of pure black), modal panel `bg-cream` with `border-line`.
- **Toasts / alerts:** keep semantic intent (success/warn/danger), use the semantic tokens above.

---

## Step 7 — Things to NOT change

- Schedule grid cell role colors (see step 3 critical note)
- Any layout, breakpoint, spacing, or grid behavior
- Component logic, hooks, state, API calls, routing
- Existing dates, times, role labels, employee data
- The `lineup` color scheme (if there's a separate lineup view)
- Print styles (if any exist) — check but don't restyle them in this pass

---

## Step 8 — Verification

After all changes, do these checks and screenshot/report each:

1. App boots locally with no console errors.
2. Header shows the Sophra wordmark top-left, on a cream background.
3. Schedule view loads — role-colored cells still have their original colors.
4. Buttons (primary + secondary) look right and have hover states.
5. Forms (login, any inputs) have the new focus styles, no leftover blue rings.
6. Favicon shows up in the browser tab.
7. Tab title says "Sophra Schedule".
8. Mobile breakpoint (resize to ~390px wide) — header logo doesn't wrap or overflow.
9. Run a search for `#fff`, `#ffffff`, `white`, `#f9fafb`, `#1f2937`, `gray-*`, `slate-*`, `blue-*`, `indigo-*` in the codebase — flag any leftovers and ask me before deciding what to do.
10. Lighthouse a11y check on the main schedule page — color contrast should be ≥ 4.5:1 for body text. Brown on cream and olive on cream both pass; flag anything that doesn't.

---

## Reference files

- Brand sheet (one-page visual summary): `C:\Users\refet\OneDrive\Desktop\AI Projects\Scheduler Reader\Sophra Brand\Sophra Brand Sheet.pdf`
- Vector wordmark: `Sophra Brand\source\wordmark.svg`
- Vector icon (transparent): `Sophra Brand\source\icon.svg`
- All raster exports: `Sophra Brand\logo\`, `Sophra Brand\icon\`, `Sophra Brand\favicon\`, `Sophra Brand\social\`

---

## Workflow expectation

Work in small commits, one section at a time:
1. Brand assets added + favicon wired
2. Color tokens defined
3. Header + logo
4. Typography
5. Component pass (buttons, inputs, cards)
6. Tables + modals
7. Verification + cleanup of stragglers

Show me a screenshot after each commit before moving to the next. If you find anything ambiguous (e.g., a color you can't tell whether it's "decorative" or "operational"), stop and ask.
