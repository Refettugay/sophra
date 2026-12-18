# Implementation Prompt — Tip Calculator: PDR/Party Channel + Buyout Mode

You are implementing two related features in the Sophra tip calculator (Palo Alto
engine). Both live in the `launcher` app. Work in a branch, keep `tsc`/build/lint
green, and add unit tests. The two features are independent but touch the same
files, so do them in one pass.

## Where things live (read these first)

- `launcher/src/app/(app)/tips/tip-math.ts` — pure math. Palo Alto engine is
  `computeShiftPaloAlto` / `computePeriodPaloAlto`; types `PaShiftInput`,
  `PaServer`, `PaBar`, `PaWorker`, `PaShiftResult`, `PaPersonPayout`, `PaRole`,
  `PaRates`, `PALO_ALTO_DEFAULT_RATES`.
- `launcher/src/app/(app)/tips/pa-types.ts` — persistence + resolution.
  `PaShiftData` (`servers` map + `bar`), `PaMoney {net,cash,cc}`, `PaAdjustments`,
  `resolvePaShift`, `resolvePaPeriod`, `computePaResolved`, `PaResolvedShift`.
- `launcher/src/app/(app)/tips/PaloAltoCalculator.tsx` — manager calculator UI.
- `launcher/src/app/(app)/tips/PaSettingsDrawer.tsx` — per-location rate settings.
- `launcher/src/app/(app)/tips/actions.ts` — save/finalize server actions
  (persists `PaAdjustments` into `tip_periods.shifts_json`).
- `launcher/src/lib/tips.ts`, `tips-access.ts`, `permissions.ts` — access gating.
- Staff self-view: `scheduling/src/app/(staff)/my-tips/page.tsx`,
  `scheduling/src/lib/my-tips.ts`, `scheduling/src/lib/pa-resolve.ts`.

Guiding principle for BOTH features: the per-shift result must keep the existing
`PaShiftResult` / `PaPersonPayout` shape so `computePeriodPaloAlto`, finalize, and
the staff view roll up unchanged. `shifts_json` is JSON — extend the persisted
shape with optional fields, no DB migration required; normalize defaults so old
saved periods still parse.

---

## Feature 1 — PDR / Party channel

**Rule.** Parties booked by an event coordinator are rung under one shared "PDR
Server" account. Do NOT model PDR as an employee. Model it as a non-person money
channel on the shift, exactly like the existing `bar` channel. Its net sale drives
the normal server tip-outs; its CC leftover is split EQUALLY among the servers
working THAT shift (not the whole roster); rare cash likewise. Reconciliation must
still hold.

### Data model
- Add optional `pdr?: PaMoney` to `PaShiftData` (`pa-types.ts`) alongside `bar`.
- Add `pdr: PaBar` (or a `{netSale,cashTips,ccTips}` shape mirroring `bar`) to
  `PaShiftInput` (`tip-math.ts`).
- Add `paPdrOf(adj, key)` helper mirroring `paBarOf`; default `ZERO_MONEY`.
- `resolvePaShift` builds `input.pdr` from `adj.shifts[key]?.pdr`.

### Math (`computeShiftPaloAlto`)
Fold PDR into the SERVER aggregates before any split:
- `serverNet += pdr.netSale` (so support/host/BOH/bartender tip-out bases include
  party sales).
- `serverCc  += pdr.ccTips`  (so the leftover, split equally by `wServers`,
  includes the party CC).
- `serverCash += pdr.cashTips` (rare; equal server split).
Everything downstream (tip-out totals, `serverLeftoverEach = (serverCc −
serverTipOutTotal)/wServers`, reconciliation `ccPool = serverCc + barCc`) then just
works — but remember `ccPool` must now include `pdr.ccTips` (it will, since it's in
`serverCc`). Do NOT add PDR as a `PaServer` (that would change `wServers`).

### UI (`PaloAltoCalculator.tsx`)
Add a "PDR / Party" money input box (Net / CC / Cash) next to the Bar box for the
shift. Manager-editable. No new person row.

### Persistence / staff view
- `actions.ts`: persist `pdr` in the shift payload; normalize missing `pdr`.
- Staff view: no change needed if it consumes `PaPersonPayout` totals; verify the
  server leftover reflects PDR.

### Tests
- Reconciliation with a PDR amount present.
- PDR leftover splits only across that shift's working servers (a server on a
  different shift/day gets $0 of it).
- Partial-shift weighting still applies to the PDR-inflated leftover.

---

## Feature 2 — Buyout mode (per-shift toggle)

**Rule.** A per-shift (Lunch/Dinner) manager-only "Buyout" toggle swaps the shift
onto a simplified engine. One pooled Net Sale + CC Tips (+ rare cash) for the whole
event. Three buckets only:
- **Kitchen (BOH):** `net * bohPct` (default 2.5%), lump.
- **Support pool:** `net * supportPct` (default 5.5%), split EQUALLY among
  busser + barback + hostess + expo + stock.
- **Server pool:** `cc − kitchen − supportTotal`, split EQUALLY among
  servers + bartenders. Cash splits equally among the server pool.
The normal Host/Bartender/Barback per-role tip-outs are NOT applied. Rates are
flat/fixed.

### Data model
- Add to `PaAdjustments` (`pa-types.ts`):
  - `buyout?: Record<string, boolean>` keyed by `"YYYY-MM-DD|Meal"` (toggle).
  - Reuse `PaShiftData.pdr`/`bar`? No — add `buyoutMoney?: Record<string, PaMoney>`
    keyed by `"date|meal"` for the pooled event entry (net/cc/cash).
  - Normalize both in `normalizePaAdjustments` / `emptyPaAdjustments`.
- Buyout rates on `PaRates` (or a `PaBuyoutRates`): `buyoutSupport` (0.055),
  `buyoutBoh` (0.025). Add to `PALO_ALTO_DEFAULT_RATES` and settings.

### New engine (`tip-math.ts`)
Add `computeShiftBuyout(pooled: PaMoney, workers: PaWorker[], rates): PaShiftResult`:
```
kitchen      = pooled.net * buyoutBoh
supportTotal = anySupport ? pooled.net * buyoutSupport : 0
serverPool   = pooled.cc - kitchen - supportTotal
wSupport = Σ weight of workers in {busser,barback,host,expo,stock}   // hostess = host role
wServer  = Σ weight of workers in {server,bartender}
supportEach = wSupport>0 ? supportTotal/wSupport : 0
serverEach  = wServer>0  ? serverPool/wServer   : 0
cashEach    = wServer>0  ? pooled.cash/wServer  : 0
payouts: support-bucket person → cc = supportEach*w
         server-bucket person  → cc = serverEach*w, cash = cashEach*w
         boh → excluded from per-person (kitchen is the lump)
bohLump = kitchen; ccPool = pooled.cc
reconcile: Σpayouts.cc + bohLump == ccPool
```
Provide a role→bucket helper: `server|bartender → "server"`;
`busser|barback|host|expo|stock|support → "support"`; `boh → "kitchen"`.

### Resolution routing (`pa-types.ts`)
In `resolvePaShift` (or `computePaResolved`), if `adj.buyout[key]` is true, build a
buyout input from `adj.buyoutMoney[key]` + the resolved working workers and call
`computeShiftBuyout` instead of `computeShiftPaloAlto`. Return the same
`PaResolvedShift`/result contract. `computePeriodPaloAlto` needs no change if it
consumes the per-shift result; if it calls `computeShiftPaloAlto` directly, branch
on the buyout flag there too.

### UI
- `PaloAltoCalculator.tsx`: per-shift "Buyout" toggle (manager-gated via
  `tips-access`). When ON: hide the per-server money grid, show a single
  Net Sale / CC Tips / Cash entry; keep the roster list (drives pool headcounts);
  show a clear "BUY OUT" banner. Allow per-person server/support side override
  using the existing role-pin mechanism.
- `PaSettingsDrawer.tsx`: buyout rate fields (support 5.5%, BOH 2.5%).

### Persistence / finalize / staff view
- `actions.ts`: persist `buyout` + `buyoutMoney`; normalize defaults.
- Staff view: a buyout shift contributes normal `PaPersonPayout` rows — verify it
  appears in "my tips" like any other shift.

### Tests (golden — must reconcile to the 3/12/2026 sheet)
- net=$32,500, cc=$6,175; 8 servers, 6 support + 1 expo + 1 stock.
- Expect: kitchen $812.50; supportEach $223.4375; serverEach $446.875;
  Σpayouts + kitchen == $6,175.
- Empty-bucket cases: no support present → supportTotal not charged / no div-by-0;
  bartender present → shares the server pool equally; hostess/barback present →
  share the support pool equally.

---

## Acceptance criteria
- `tsc`, build, and lint clean; new unit tests pass.
- Old saved periods (no `pdr`/`buyout` fields) still load and compute identically.
- Non-buyout, non-PDR shifts produce byte-identical payouts to before (regression).
- Both new toggles/inputs gated to manager role.
