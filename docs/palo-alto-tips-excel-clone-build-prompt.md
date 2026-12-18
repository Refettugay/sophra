# Build Prompt — Palo Alto Tips as a faithful Excel clone (Sophra-skinned)

> For Code Mode, in the Sophra repos (`launcher` = manager Tip tool, `scheduling`
> = staff self-view + mirrored math). **This supersedes the "clean role-based
> engine" direction** in `palo-alto-tips-implementation-prompt.md` for how the
> math is built. Reuse that doc and the role-mapping fix only where noted.

## Why this approach
The owner is replacing a shared Excel sheet. Pain points to solve:
- Staff accidentally broke the sheet's formulas → password-locked it → then staff
  couldn't see their tips and assumed something shady. We want **no password**.
- So: rebuild the **exact Excel** inside the Palo Alto tab, Sophra-skinned. Staff
  only ever type their **sale** and **tip**; every formula is baked into the app
  and read-only, so there is nothing to break and nothing hidden. A **manager**
  has full "Excel password" powers (edit lineup, roles, percentages, manual
  dollar amounts). Everyone can view.

## Owner decisions (locked)
1. **Exact Excel parity.** Reproduce the workbook's numbers **as they compute
   today, including the known quirks.** Do **NOT** apply the "corrected rules"
   from the other docs (no tiered bar-support, no barback-in-pool change, etc.).
   The workbook is the source of truth and the test oracle.
2. **Lineup from the Schedule, fully manager-overridable.** Auto-load who worked
   from the Schedule and bucket by position, but the manager can fix a wrong
   lineup and override anything (roles, rates, dollar amounts).
3. **Faithful grid clone** of the spreadsheet layout, in Sophra's skin.

## Source of truth — use **V2**
`docs/Meyhouse Palo Alto Tip Excel Sheet v2.xlsx` (committed alongside this doc)
is the current workbook. The older `…Tip Excel Sheet.xlsx` (V1) is **superseded**.
14 day-sheets `Sat1…Fri2`, plus `TOTALS` (per-person rollups + rate config rows)
and `CASH`. **Port the formulas cell-for-cell from V2** and verify the app
against it.

### What changed V1 → V2 (apply this)
- **Dinner support tip-out is now conditional on barback presence** (previously a
  flat 5%). Day-sheet `D39` changed to
  `=IF(COUNTA($L$46:$N$46)=0, TOTALS!$G$63 /*4.5%*/, TOTALS!$E$63 /*5%*/)`, backed by
  a new config cell **`TOTALS!G63 = 4.5%`** ("if there is barback"). Trigger = the
  barback name columns (`L:N`, i.e. Bartender Junior/Freshman) being empty.
  **Simple present/absent — NOT tiered.** (The bartender split 1.0%/1.5% was already
  conditional in V1 and is unchanged.)
- No other formula/logic changes. Remaining workbook differences are just new
  daily sale/tip data and a few **manual one-off cell edits** on the `Sat1` dinner
  totals row (`+9` on several people, `/2` on one) — treat these as manager manual
  adjustments, not formulas (see Verification). Two reasonable implementation strategies — pick one:
- **(A) Hand-port** each formula into pure TypeScript per-shift compute functions
  (fits the existing `tip-math.ts` pure-function pattern; most maintainable).
- **(B) Headless formula engine** (e.g. HyperFormula) that evaluates the actual
  cell formulas behind a custom-rendered grid (maximum literal parity, adds a dep).

Recommended: **(A)**, with the workbook as an automated parity oracle in tests.

## Workbook structure to replicate (per day-sheet)
Two independent blocks: **Lunch** (rows ~2–29) and **Dinner** (rows ~31–58).
Each block, left-to-right:
- **Server columns** (E…O) + a **BAR** channel column (P).
- Input rows: `NET SALE`, `CASH TIPS`, `CC TIPS` per column; a `TIP %` display row.
- `TO THE POOL` = CC tips only.
- **Tip-out rows** (each = column net × a rate): `Support`, `Host`, `BOH`,
  `Bartender`, `Barback`; plus the BAR column's own tip-outs.
- `Remaining` = (CC pool − tip-outs) ÷ # servers (equal per server).
- **Distribution matrix** (rows ~16–29 / 45–58): role buckets across the top
  (`SUPPORT`, `EXPO`, `STOCK`, `BARBACK`, `BARTENDERS`, `HOSTS`), staff names in a
  row, and each server's tip-out split equally among the people in each bucket →
  a per-person, per-shift amount. The BAR row redistributes the bar channel
  (to bartenders, or to support when no bartender works).
`TOTALS` sheet = sums every person across all 14 days × 2 shifts (Server /
Support / Bar / Host) + the editable **rate config**. `CASH` sheet = per-person
cash accumulation + a paid/distributed marker (envelope, separate from paycheck).

### Rate config (TOTALS sheet — make manager-editable, defaults below)
- **Server→Support tip-out:**
  - **Dinner:** **5.00% when any barback (Bartender Junior/Freshman) works the
    shift; 4.50% when no barback works.** Implemented in V2 via
    `IF(COUNTA(barback cols L:N)=0 → 4.5%, else 5%)` (`TOTALS!G63=4.5%`,
    `E63=5%`). **Present/absent switch — not tiered.** This is now part of the
    workbook, so it's a straight parity target (no exception).
  - **Lunch:** **6%** (lunch has no Core bartender), exactly as the sheet does.
- **Server→Bartender tip-out:** **1.00% when a barback works; 1.50% when no
  barback works** (unchanged — matches the workbook).
  - Net effect at dinner: server→(support + bartender) always totals **6%** —
    split **5.0 / 1.0** with a barback, **4.5 / 1.5** without.
- Host **1%**, BOH **2.5%**.
- Bar→support: flat **5.5%** *(this is the sheet's actual behavior — keep it; do
  not tier it)*. Bar→barback: tiered by barback count **0 / 3 / 5.5 / 4.5%**.
  Bar→expo: **1.5%**.
- Support-pool division differs lunch vs dinner exactly as the sheet does
  (lunch excludes barback from the divisor; dinner includes it) — **replicate
  the sheet, do not "fix" it.**

⚠️ Because we want parity, **mirror the workbook's formulas precisely, quirks and
all.** Any "improvement" must be a separate, owner-approved change later.

## What to build

1. **Faithful grid UI** in the Palo Alto tab (when `tip_rules.calc_model =
   'palo_alto'`): Lunch then Dinner blocks per day, the tip-out rows, and the
   per-person distribution matrix, plus `TOTALS` and `CASH` views — laid out like
   the spreadsheet but in Sophra's colors/typography. **Input cells editable;
   every formula cell read-only/derived.** Live recalculation on input.
2. **Compute layer** — port the workbook formulas (strategy A/B above) into the
   `launcher` tip-math and **mirror verbatim** into
   `scheduling/src/lib/tip-math.ts` (PA functions already exist —
   `computeShiftPaloAlto` etc.; rebuild them for cell-exact parity).
3. **Lineup = Schedule + manager override.** Resolve the shift roster from the
   Schedule (reuse the role-map fix in `palo-alto-tips-role-mapping-fix-prompt.md`
   so the auto buckets are right: Server→server, SA→support, Stocker→stock,
   Expo→expo, Bartender Core→bartender, Bartender Junior/Freshman→barback,
   Hostess→host, Kitchen→boh lump; unmapped → excluded, not support). The manager
   can **add/remove/swap** people, mark called-off/on-call, and **re-bucket** any
   person for the shift.
4. **Manager = the "Excel password."** A manager (tips.manage) can edit
   **everything**: the rate percentages (per location, in `rate_config`), the
   lineup/roles, and **manual dollar adjustments** (per-person, per-shift override
   that the engine adds on top / replaces, with a note). Keep an adjustments
   layer in the period's `shifts_json` so overrides persist and are auditable.
5. **Permissions / no password.** Reuse the `TIPS` keys: anyone with access can
   **view** the whole grid (transparency, no password); **staff** can enter their
   **own** sale/cc/cash for their shift (tips.entry); **managers** edit anything
   (tips.manage). No lock screen.
6. **Persistence.** One `tip_periods` row per bi-weekly period (Sat-anchored).
   Open period = editable; finalize = immutable snapshot (rules, lineup, inputs,
   per-person CC + cash, TOTALS, CASH ledger). Reuse the existing PA load/save/
   finalize actions, extended for the grid + adjustments + cash.

## Roster list UX — collapsible call-offs (applies to BOTH Palo Alto & Meze)
The staff-on-shift list currently mixes called-off / on-call people (faint
strikethrough) in alphabetically with people who worked, which is hard to read.
Change the shared roster-list component so each **role section** (Servers,
Support, Expo, … for PA; Server/Support/etc. for Meze) separates worked from
not-worked:

- **Default view shows only people who count** (worked = active, **plus** on-call
  who were called in), sorted as today. Section header shows the worked count,
  e.g. *"Servers · 5 worked"*.
- **Called-off and on-call-not-called-in collapse into one expandable row** at the
  bottom of that section: *"▸ 3 didn't work — Leyla, Mahmut, Randy"*. It's a
  button (`aria-expanded`); tapping expands the dimmed rows beneath it.
- **Drop the strikethrough** on those names — the group label already conveys it;
  just **dim** them. Keep the role + status pills.
- **Each expanded off-row keeps its role dropdown and a "call in" action**, so the
  manager can pull someone back into the worked group or re-bucket them without
  leaving the list. Calling someone in moves them up into the worked group and
  into the tip math (their `working` flag flips), matching the existing engine.
- **Source of "worked vs not" is the same `working` flag the tip math uses** —
  the list grouping and the calculation must never disagree.
- Collapsed by default on load. (Optional: remember expanded/collapsed per section.)

Build this in the shared component so Palo Alto and Meze both get it; verify it
renders correctly in both calculators and that calling a person in updates both
the list and the payout.

## Verification (must pass before "done")
- **Parity oracle:** load every populated shift from the workbook (all 14 days ×
  Lunch+Dinner), feed the same inputs into the app's compute layer, and assert
  **every per-person amount, every tip-out, and the TOTALS + CASH rollups match
  the workbook to the cent.** Make this an automated test against the committed
  V2 `.xlsx`. V2 already includes the conditional dinner-support rule, so this is
  straight parity — no exceptions. **Manual-override caveat:** a few output cells
  in V2 were hand-edited (e.g. `Sat1` dinner row 58: `=SUM(...)+9`, `=SUM(...)/2`).
  These are manager manual adjustments, not formulas — the oracle must compare
  against the **template formula's** value and skip/whitelist cells whose stored
  formula deviates from the template (don't expect pure compute to reproduce a
  `+9`). They double as a real test case for the manual-adjustment feature.
- **Golden anchor (from V2):**
  - *Sat1 Lunch* (clean, no manual edits) — CC pool **673.70**; each server's
    remaining **184.45**; no host this shift (host total 0). Use this as the
    hand-checkable anchor.
  - Derive all other expected values **programmatically from V2's cached cell
    values**, not from hand math (V2's input data differs from V1, so the old
    anchors are stale). *Sat1 Dinner* has 1 barback (Can Cansu) → dinner support
    = 5%; note its row-58 totals include the manual `+9`/`/2` edits, so anchor on
    its formula-derived cells, not the overridden ones.
- **Reconciliation** each shift: Σ per-person CC payouts + BOH lump = CC pool.
- **No-break / transparency checks:** a staff user can edit only their own
  sale/tip and can view everything; a manager can edit lineup, rates, and post a
  manual dollar adjustment that flows through correctly.
- **Meze untouched (math):** regression-test an existing Meze period's numbers.
- **Roster list:** in both PA and Meze, called-off/on-call people are collapsed
  out of the worked list by default, expand on tap, and "call in" moves a person
  into the worked group **and** into the payout (working flag flips); no
  strikethrough in the grouped view.

## Edit-rights matrix
| Action | Staff | Manager |
|---|---|---|
| View entire Palo Alto grid / totals / cash | ✅ | ✅ |
| Enter own net sale / CC / cash for their shift | ✅ | ✅ |
| Edit another person's inputs | ❌ | ✅ |
| Fix lineup (add/remove/swap, on-call/called-off) | ❌ | ✅ |
| Re-bucket a person's role for a shift | ❌ | ✅ |
| Edit rate percentages | ❌ | ✅ |
| Manual dollar adjustment (+ note) | ❌ | ✅ |
| Finalize / reopen a period | ❌ | ✅ |

## Open items
1. **Manual-adjustment semantics** — should a manager $ override *replace* a
   person's computed amount, or *add* to it? (Default: an explicit per-person
   delta with a note; confirm.)
2. **Cash distribution UI** — confirm the CASH view should show, per person, total
   cash accrued this period + a "given (envelope)" checkbox.
3. **Mobile** — faithful grid is dense; confirm desktop-first is acceptable for
   the manager view, with a simplified read-only self-view on phones for staff.
