# Schedule page — compact the top toolbar

## What's wrong

The Schedule page currently uses ~5 stacked rows above the schedule grid, eating roughly 220px of vertical space before the data starts. On laptop screens this means fewer staff rows are visible without scrolling.

Current layout (top to bottom):
1. `<h1>Schedule</h1>` + week navigation (← Today → "Week of May 4, 2026")
2. `SORT: [By position group ▼]`
3. `LOCATION: [All] [• Palo Alto] [• Sunnyvale] [• Meze Kebab]`
4. `[Repeat last week] [Print] [Publish week]` + `Hours: 855.5h · Labor cost: $413 · Palo Alto: 459h · $413 · ...`
5. `Tip: drag a staff name from the left column onto any cell to create a shift...`

I want this collapsed into **at most 3 rows** (ideally 2 + a small tip line) without removing any feature.

---

## Target layout

**Row 1 — Title + week nav + stats (right-aligned)**
```
Schedule (smaller — h2 size, weight 500)   |   ← Today →   Week of May 4, 2026   ·   855.5h · $413 · PA 459h · SV 285h · MK 112h
```
- Drop the H1 down to ~20–22px (was probably 30–36px). Just `Schedule` is fine — the top bar already says "Schedule" so this is more of a visual anchor than a critical heading.
- Week navigation stays on the right.
- Move the Hours / Labor cost stats line to **the right side of this row** as a compact summary. Reduce wording: `855.5h · $413 · PA 459h · SV 285h · MK 112h` (keep the colored dots before each location).
- If the row gets too long on narrower screens, the stats wrap below — that's fine.

**Row 2 — All controls in one line**
```
SORT [By position group ▼]   LOCATION [All] [• PA] [• SV] [• MK]   |   [Repeat last week] [Print] [Publish week]
```
- Put SORT, LOCATION filters, and action buttons on the same horizontal row.
- `LOCATION:` label can be dropped if pills make context obvious — your call.
- Action buttons (Repeat last week / Print / Publish week) align to the **right** of this row.
- Use a thin vertical divider (`1px solid var(--line)` or equivalent, height ~24px) between the filter group and the action buttons.

**Row 3 — Tip (optional, much smaller)**
- Convert the Tip line from a full-width paragraph into a tiny inline hint or a `?` info icon next to the "Schedule" title that shows a tooltip on hover.
- If keeping it inline, set it at 12px, muted color (`--ink-muted` or `#6B6358`), no background. One single line max. Better yet: drop it entirely on screens above ~768px and only show on first visit (sessionStorage flag) — but only if that's quick to implement.

---

## Spacing reductions

Beyond the row consolidation, also tighten:

- Vertical gap between rows: target `12px` between rows (likely currently `24–32px`).
- Top padding above Row 1: target `16px` from the top bar (likely currently `32–48px`).
- Bottom padding below the last row before the grid: target `12px`.
- The button heights can stay the same — don't shrink the buttons themselves, just the spacing around them.

Net result: total header height from below the top bar to the top of the COVERAGE row should drop from ~220px to roughly **~110–130px**.

---

## Hard constraints — DO NOT change

- The Sophra brand colors, fonts, button styles applied in the previous re-skin pass. This is a layout-density change only, not a re-skin.
- The schedule grid below — pixel-for-pixel untouched.
- The COVERAGE row below the grid header.
- Any role colors (Hostess pink, Server blue, SA yellow, Bartender Core gold, Junior, Freshman, Expo green, Stocker gray).
- The functionality of any control: SORT dropdown, LOCATION filters (multi-select behavior), action buttons, week nav arrows, "Today" button — all behave exactly as before.
- The top bar (Sophra logo + Schedule wordmark + user menu + Sign out). It's already compact.
- The left sidebar (Manage / My View nav). Untouched.

---

## Mobile / narrow screens

On screens below ~900px wide, allow the stats line to wrap below the title, and allow the action buttons to wrap below the filters. Don't introduce any horizontal scrollbar in the toolbar. Keep tap targets ≥ 40px tall.

---

## Verification

After the change, screenshot both:
1. The Schedule page on a 1920×1080 viewport — confirm header is compact and at least one more staff row is visible compared to before.
2. The Schedule page at 1280×800 — same check.
3. Mobile width 390px — controls wrap cleanly, nothing overlaps.

Then run through the controls to confirm:
- SORT dropdown opens and changes order.
- LOCATION pills toggle filters.
- "Today" jumps to current week.
- Arrow buttons advance/rewind the week.
- Repeat last week / Print / Publish week all still trigger their existing handlers.
- Hours / Labor cost numbers update when you change location filter (if that was the previous behavior).

If any of those break, revert and tell me what conflicted.

---

## Workflow

Make this a single focused commit titled something like `compact: tighten schedule page top toolbar`. Show me a before/after screenshot before merging.
