# Schedule App — Refined Design Language Pass

## What this is

A polish pass on `schedule.runsophra.com` that establishes a **three-tier surface architecture** (warm brand chrome + clean white canvas) and elevates the visual language toward what high-end agency sites like **Clay** (clay.global) and **Baunfire** (baunfire.com) feel like — refined typography, intentional whitespace, pill-shaped CTAs, minimal decoration, type-driven hierarchy — while keeping it a serious productivity tool.

This is the **third** pass on the schedule app:
- Pass 1 (done) — Sophra brand re-skin (colors, font, logo)
- Pass 2 (done) — Compact top toolbar
- Pass 3 (this) — Refine the visual language and split chrome from canvas

## The most important rule

**Do not touch any functionality. Do not touch the schedule grid behavior. Do not touch any role colors.**

This pass is purely visual — chrome, surfaces, typography, buttons. If at any point a change risks the schedule grid behavior, drag-and-drop, click handlers, filtering logic, week nav, or any data display — stop and revert. Visual polish only.

---

## The three-tier surface architecture (most important visual decision)

The current app is cream-on-cream everywhere — monotone and visually heavy. We're splitting it into three distinct tonal regions:

| Region | Background | Role |
|---|---|---|
| **Top bar** | `var(--brand-cream)` `#F5EFE3` | Brand identity — first thing the eye reads |
| **Left sidebar** | `var(--brand-cream)` `#F5EFE3` | Navigation chrome, same warmth as top bar |
| **Main canvas** (everything to the right of the sidebar) | `#FFFFFF` (pure white) | The work area — schedule grid, toolbars, all data |
| **Position group separator bands** (HOSTESS, SERVER, etc. row inside the grid) | `var(--brand-cream)` `#F5EFE3` | Bands of warmth that rhythmically separate role groups inside the otherwise-white grid |

The transition from the cream sidebar to the white main canvas should be marked by:
- A 1px hairline border on the LEFT edge of the canvas (`var(--line)` `#E5DFD2`)
- A `border-top-left-radius: 12px` on the canvas, so the canvas appears as a clean white panel "tucked under" the cream top bar

This gives the app three things at once:
1. **Brand identity** retained through the warm chrome
2. **Data legibility** restored by the white canvas — role colors (pink/blue/yellow/etc.) pop against white instead of getting muddied against cream
3. **Rhythmic separation** of position groups inside the grid via the cream group bands

---

## What we're borrowing from Clay & Baunfire

**Borrowing — appropriate for a productivity tool:**
- Tight tracking on headings (Clay's signature — `letter-spacing: -0.015em` to `-0.02em`)
- Lowercase, restrained brand expression (already in our wordmark)
- **Pill-shaped CTAs** — every button gets `border-radius: 9999px`. Action buttons are filled olive. Secondary buttons are ghost (transparent bg + 1px brown border).
- Eyebrow labels with caps + tracking (Baunfire's "WHAT WE DO" treatment)
- Hairline borders, never drop shadows
- Subtle motion — 200ms cubic-bezier on hover transitions

**NOT borrowing — wrong for a tool:**
- Skewed/tilted compositions
- Big ghost background text
- Full-width colored section dividers
- 3D abstract objects
- 96px hero typography

---

## Specific refinements

### 1. Logo — slightly larger

Current wordmark is too small in the top bar. Increase its visual height to **36–40px** (was probably ~28–32px). Width auto-scales since the SVG has a fixed aspect ratio. Add at least 16px of clear space to the right of the wordmark before the divider.

### 2. Top bar layout

```
[ Sophra wordmark ]  | [ SCHEDULE eyebrow ]      ··· spacer ···      [ Refet Tugay / OWNER pill ]  [ Sign out (ghost pill) ]
```

- Background: `var(--brand-cream)`
- 1px bottom border: `var(--line)`
- Padding: `12px 18px`
- Sticky, with `backdrop-filter: blur(8px)` and a slightly transparent cream `rgba(245, 239, 227, 0.92)`
- Vertical hairline divider (1px × 18px, color `#D6CDB8`) between wordmark and the SCHEDULE eyebrow
- Right side: name in body weight 500, with a small "OWNER" eyebrow pill stacked underneath (white bg, 1px line border, caps, tracked, muted color)
- "Sign out" as a **ghost pill** (transparent, 1px `var(--brand-brown)` border, brown text)

### 3. Sidebar

- Background: `var(--brand-cream)` — no border-right needed because the canvas has its own left border
- Width: ~148px
- Group labels "MANAGE" and "MY VIEW": **eyebrow style** — 10–11px, weight 500, `letter-spacing: 0.12em`, uppercase, color `var(--ink-muted)`, with `margin: 0 8px 8px` so they sit above the group
- Item rows:
  - Padding `7px 10px`
  - Border-radius `8px`
  - Inactive: transparent bg, brown text, hover bg `rgba(255, 255, 255, 0.5)` (subtle warm white tint)
  - Active: olive bg `var(--brand-olive)`, cream text, weight 500
- Icon size: 13–14px, stroke-width 1.6–1.8

### 4. Main canvas (the white region)

```html
<main class="canvas">
  <!-- toolbar + schedule grid live here -->
</main>
```

```css
.canvas {
  background: #FFFFFF;
  border: 1px solid var(--line);
  border-top-left-radius: 12px;
  border-right: none;       /* fills to viewport edge */
  border-bottom: none;
  margin-top: 6px;          /* tucks under the top bar slightly */
  padding: 14px 16px;
}
```

This is the visual "panel" that contains the work area. Everything inside it sits on white.

### 5. Page title row (toolbar — top of canvas)

```
[ Schedule ]  [ ‹ ]  [ Today (pill) ]  [ › ]   Week of May 4, 2026                 [ stats summary ]
```

- "Schedule" title: `font-size: 18px; font-weight: 500; letter-spacing: -0.02em; color: var(--brand-brown)`
- Week navigation arrows: 24×24 circular ghost buttons, 1px `var(--line)` border
- "Today" button: pill, ghost style, padding `4px 12px`
- "Week of May 4, 2026": muted text, 11px
- Stats summary on right: digits use `font-feature-settings: 'tnum'` for tabular alignment. Format: `855.5h · $413 · • PA 459h · • SV 285h · • MK 112h`. The dots before location codes use the **location color** from the existing data (PA blue, SV purple, MK orange).

### 6. Filter row (under the page title)

```
SORT [ By position group ▼ ]   LOCATION [ All ]  [ • Palo Alto ]  [ • Sunnyvale ]      [ Repeat ]  [ Print ]  [ Publish week ]
```

- "SORT" and "LOCATION" labels: eyebrow style (caps, tracked, muted, 10–11px)
- Sort `<select>`: white bg, 1px `var(--line)` border, radius 8px (NOT pill — selects stay rounded square)
- Location filter pills:
  - Active "All": filled `var(--brand-brown)` bg, cream text
  - Inactive locations: white bg, 1px `var(--line)` border, brown text, with the colored dot on the left
  - Hover: subtle bg change to `var(--surface)`
- Action buttons (right side):
  - "Repeat" and "Print": **ghost pills** — transparent bg, 1px `var(--brand-brown)` border, brown text
  - "Publish week": **filled olive pill** — `var(--brand-olive)` bg, cream text, weight 500

All buttons are full pills (`border-radius: 9999px`).

### 7. Schedule grid panel

The grid sits inside the white canvas as its own panel:

```css
.schedule-panel {
  background: #FFFFFF;
  border: 1px solid var(--line);
  border-radius: 8px;
  overflow: hidden;
}
```

- Day header row: subtle off-white `#FAF7F1`, eyebrow-style "STAFF" label, day labels muted
- COVERAGE row: same off-white background as the day header, integers visible
- **Position group separator band** (HOSTESS, SERVER, BARTENDER, etc.):
  - Background: `var(--brand-cream)` — this is the rhythmic warmth inside the otherwise-white grid
  - Padding: `8px`
  - Top + bottom 1px border `var(--line)`
  - Eyebrow-style group title with the role color dot in front: `• HOSTESS 4`
  - Inline shift template chips next to the title: white bg, 1px line border, pill shape, very small text (9–10px)
- Staff rows: white bg, 1px hairline `#EFE9DA` between rows
- Shift cells (the colored ones): keep role colors **exactly as they are** — Hostess `#F4CCCC`, Server `#CFE2F3`, SA `#FFF2CC`, Bartender Core `#FFD966`, Junior `#FFE599`, Freshman `#FFEFC1`, Expo `#D9EAD3`, Stocker `#D9D9D9`. Inner text dark and color-matched (e.g. Hostess text `#7A2A3D`, Server text `#1A4A7A`).

### 8. Buttons (global)

```css
.btn {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 5px 14px;
  border-radius: 9999px;
  font-size: 11px;
  font-weight: 500;
  font-family: inherit;
  letter-spacing: 0.005em;
  cursor: pointer;
  transition: all 200ms cubic-bezier(0.4, 0, 0.2, 1);
}
.btn-primary {
  background: var(--brand-olive);
  color: var(--brand-cream);
  border: 1px solid var(--brand-olive);
}
.btn-primary:hover { transform: translateY(-1px); }
.btn-ghost {
  background: transparent;
  color: var(--brand-brown);
  border: 1px solid var(--brand-brown);
}
.btn-ghost:hover {
  background: var(--brand-brown);
  color: var(--brand-cream);
}
.btn-soft {       /* for inactive filter pills, week-nav arrows */
  background: #FFFFFF;
  color: var(--brand-brown);
  border: 1px solid var(--line);
}
.btn-soft:hover { background: var(--surface); }
```

### 9. Inputs

```css
input, select, textarea {
  background: #FFFFFF;
  border: 1px solid var(--line);
  border-radius: 8px;
  padding: 8px 12px;
  font-size: 12px;
  color: var(--brand-brown);
  font-family: inherit;
}
input:focus, select:focus, textarea:focus {
  outline: none;
  border-color: var(--brand-olive);
  box-shadow: 0 0 0 3px rgba(74, 93, 39, 0.12);
}
```

### 10. Cards / panels (modals, settings, dialogs)

- Background: `#FFFFFF` (NOT cream — cream is reserved for chrome)
- 1px `var(--line)` border, no drop shadow
- Border-radius `12px`
- Internal padding `24px`
- Headings use eyebrow style or weight-500 with tight tracking

### 11. Motion

```css
button, a, .pill, [role="button"] {
  transition: background-color 200ms cubic-bezier(0.4, 0, 0.2, 1),
              border-color 200ms cubic-bezier(0.4, 0, 0.2, 1),
              color 200ms cubic-bezier(0.4, 0, 0.2, 1),
              transform 200ms cubic-bezier(0.4, 0, 0.2, 1);
}
```

No bouncy/spring easing. Smooth deceleration only.

---

## Hard constraints — preserve

- **All schedule grid behavior** — drag-drop shifts, cell colors, role color codes, week nav, sort, filter, publish flow.
- **All click handlers, state management, API calls.**
- **All keyboard shortcuts.**
- **The compact toolbar from pass 2** — don't undo that work.
- **The cream brand chrome on top bar and sidebar** — that's the brand identity.
- **The white canvas in the main area** — that's the new architecture decision; don't drift back to cream.

---

## Verification

After the change, screenshot:

1. Schedule page on 1920×1080 — confirm three-tier surface (cream chrome, white canvas, cream group bands inside grid).
2. Confirm the canvas has rounded top-left corner where it meets the top bar.
3. Hover states on Publish (filled olive pill), Repeat/Print (ghost pills), sidebar items, filter pills.
4. Form input focus state with olive ring (no harsh blue).
5. Mobile width 390px — pills wrap cleanly, canvas still has the rounded corner.
6. Run through every interactive element: drag a shift, change sort, toggle filters, click Today, advance week, click Print, click Publish week.

Run a final search for `#fff`, `#ffffff`, `white`, `#1f2937`, `gray-*`, `slate-*`, `blue-*`, `indigo-*`, `gray-100/200/...`, `bg-gray-*` in the codebase. Flag any leftover Tailwind/generic utility colors and ask before deciding what to do with them.

---

## Reference mockup

The visual target was approved against a mockup that establishes:
- Cream top bar + cream sidebar (warm brand chrome)
- White main canvas with rounded top-left corner
- Cream group separator bands inside the schedule grid (HOSTESS, SERVER, etc.)
- Pill-shaped buttons throughout
- Eyebrow caps labels for SORT, LOCATION, OWNER, MANAGE, MY VIEW, STAFF, COVERAGE, group titles

If anything ambiguous arises, default to "more white in the canvas, more cream in the chrome." Don't blur the boundary.

---

## Workflow

Single focused commit titled `style: three-tier surface architecture and refined design language`. Push a before/after screenshot pair before merging.
