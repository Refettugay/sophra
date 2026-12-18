# Implementation Prompt 2 — Tip Calculator: PDR dual entry + ECF, and Lunch bartender→SA

Two changes to the Palo Alto tip engine, done in one branch. Keep `tsc`/build/lint
green and add unit tests. See `docs/Tip-System-Decisions-Log.md` for the full
rationale. NOTE: the earlier PDR "shift-level channel" idea (Prompt 1) is SUPERSEDED
by Feature A below — if that channel was built, replace it with this per-server
model.

## Where things live (read first)
- `launcher/src/app/(app)/tips/tip-math.ts` — pure math: `computeShiftPaloAlto`
  (`meal` param: "lunch" | "dinner"), `computePeriodPaloAlto`, `PaShiftInput`,
  `PaServer`, `PaRates`, role buckets.
- `launcher/src/app/(app)/tips/pa-types.ts` — `PaShiftData`, `PaMoney {net,cash,cc}`,
  `PaAdjustments`, `resolvePaShift`, normalizers.
- `launcher/src/app/(app)/tips/PaloAltoCalculator.tsx` — the per-server entry modal
  (the one with Net Sale / Cash / Service charge / CC Tips + PDR/Floater toggles).
- `launcher/src/app/(app)/tips/actions.ts` — save/finalize into
  `tip_periods.shifts_json`.
- Staff mirror (separate repo, must match): `scheduling` → `tip-math.ts`,
  `pa-resolve.ts`, `my-tips.ts`. Make the matching edits there too.

`shifts_json` is JSON — add OPTIONAL fields and normalize defaults so old saved
periods load and compute identically. No DB migration. Regression: shifts without
these new inputs must produce byte-identical payouts.

---

## Feature A — PDR per-server dual entry + ECF (replaces the shift-level PDR channel)

**Goal.** A single server can have BOTH regular dining-room sales and PDR party
sales (two Toast reports). Let them enter each separately on that server's own entry,
and subtract the Event Coordinator Fee from the PDR net before tip-outs. Distribution
is UNCHANGED: a server's PDR net (after ECF) feeds the tip-out base, PDR CC flows
into the pool, and the server leftover still splits EQUALLY among that shift's
working servers.

### Data model (`pa-types.ts`)
- Extend the per-server money shape so each server can carry a regular entry AND a
  PDR entry. Add optional `pdr?: { net:number; cash:number; cc:number; ecf:number }`
  to the per-server record in `PaShiftData.servers[userId]` (keep the existing
  fields as the "regular" entry). `ecf` is a plain dollar amount.
- Normalize missing `pdr`/`ecf` to zero.

### Math (`tip-math.ts`, `resolvePaShift`)
For each server, compute the values that feed `computeShiftPaloAlto`:
- `netSale  = regular.net + max(0, pdr.net − pdr.ecf)`   (ECF is a simple dollar
  subtraction off the PDR net ONLY; never below 0)
- `ccTips   = regular.cc + pdr.cc`
- `cashTips = regular.cash + pdr.cash`
(Service charge continues to be handled exactly as today.)
No change to the split logic itself — the leftover still = `(Σ serverCc −
serverTipOutTotal) / wServers`, equal across the shift's servers.

### UI (`PaloAltoCalculator.tsx`)
- Keep the existing block as "Regular · Dining room".
- The **PDR toggle** now REVEALS a second "PDR · Party" block on that server: Net
  sale (incl. ECF), **Event coordinator fee** (dollar box, shown as a deduction),
  Cash tips, CC tips. Show a live "Net after ECF = net − ecf" and a combined
  totals footer (combined net after ECF, combined total tips).
- Party sales are entered ONCE (by the primary server). A secondary PDR server
  leaves all boxes blank and still gets an equal share by being on the roster.
- **Floater toggle** stays: marks a server with no sales of their own who still
  shares the server pool equally (counts in `wServers`, contributes no tip-out).
  Rare. No math beyond "include in the equal split".
- Drop the old "PDR = had no sales of your own" semantics — the roster
  (call-off/remove) already determines who worked; blank boxes = $0 own sales but
  still a pool-sharer.

### Tests
- A server with regular + PDR entries: ECF subtracts from PDR net only; tip-out base
  = regular.net + (pdr.net − ecf); reconciliation holds.
- PDR leftover splits equally across that shift's working servers only (off-shift
  server gets $0).
- Secondary server with all-blank boxes still receives an equal share.
- Floater (blank, flagged) receives an equal server share.

---

## Feature B — Lunch: bartender & barback are treated as SA

**Rule (LUNCH ONLY, automatic — no toggle).** Any bar-role worker scheduled at lunch
— Core bartender AND junior/freshman barback — is reclassified to SA (support). No
bartender or barback pool exists at lunch.

### Math (`computeShiftPaloAlto`, `meal === "lunch"` branch)
- Before counting roles, remap workers with role `bartender` or `barback` → `support`
  for lunch. Consequence: `nBartender = nBarback = 0` at lunch.
- Support tip-out uses the 6% no-bartender lunch rate (`supportNoBartender`); NO
  server→bartender tip-out (`serverBartenderTotal = 0`).
- The reclassified staff share the server→support pool equally with the rest of the
  support group (support + busser + expo + stock).
- **Bar sales at lunch:** `barBoh = barNet * bohPct` (2.5%) as usual. The ENTIRE
  remaining bar CC (`barLeftover = barCc − barBoh`) is split EQUALLY across the
  WHOLE support group — divide by `wSupportPool` (support + busser + expo + stock +
  reclassified bar staff), NOT `wSupportOnly`. SUPPRESS the dinner bar carve-outs at
  lunch: no `barSupport` (5.5%), no `barExpo` (1.5%), no tiered `barBarback`.
- **Dinner unchanged:** keep bartender/barback pools, tiered bar→barback, bar→support,
  bar→expo, and the existing bartender-keeps-leftover behavior.

### Tests (lunch)
- Bartender scheduled at lunch: appears in the support payout (equal SA share),
  no separate bartender payout, support rate = 6%, server→bartender tip-out = 0.
- Barback scheduled at lunch: same treatment (shares SA pool).
- Bar sale at lunch with expo present: only BOH 2.5% comes off; the rest splits
  equally across SA+busser+expo+stock+bar staff (no bar→expo/bar→support carve-out).
- Dinner regression: a shift with a bartender + bar sale pays out byte-identical to
  before.

---

## Acceptance criteria
- `tsc`, build, lint clean; new tests pass in BOTH repos (launcher + scheduling).
- Old saved periods load and compute identically; non-PDR dinner shifts unchanged.
- PDR + Floater controls manager-gated as today.
- Commit summarizing both features; push branch `feat/tips-pdr-dualentry-and-lunch-sa`
  and open a PR for each repo (launcher + scheduling mirror). Report test output,
  especially the lunch bar-leftover split and PDR reconciliation.
