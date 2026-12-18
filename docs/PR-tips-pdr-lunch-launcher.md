**Title:** feat(tips): PDR per-server dual entry + ECF, and lunch bar staff pooled as SA

**Base:** `main` ← **Compare:** `feat/tips-pdr-dualentry-and-lunch-sa`
https://github.com/Refettugay/runsophra-launcher/compare/main...feat/tips-pdr-dualentry-and-lunch-sa?expand=1

---

Implements `docs/Tip-Features-Implementation-Prompt-2.md` (both features). Staff mirror: Refettugay/shift-scheduler, same branch name, which also carries **migration 0074**.

> ⚠️ **Apply migration 0074 to prod before merging this PR.** Without it, PDR boxes are refused by `tip_set_cell` (the calculator puts the stored value back; the kiosk says "PDR entries can't be saved yet — ask a manager"). Everything else works with or without it.

## Feature A — PDR per-server dual entry + Event Coordinator Fee
- `servers[uid].pdr = { net, cash, cc, ecf }` sits next to the regular entry (all optional, missing = $0, no data migration).
- Engine: tip-out base = `regular.net + max(0, pdr.net − pdr.ecf)`. PDR cash and CC join the pool. The leftover still splits **equally** across the shift's working servers.
- Manager calculator: the PDR flag reveals a **PDR · Party** block in that server's column with net (incl. ECF), the ECF shown as a deduction, cash, CC, net after ECF, and combined net and tips. It's manager-gated. The block also stays visible whenever money is stored, so PDR money can never be hidden.
- Kiosk: on a server row, PDR reveals the same block. It saves atomically with the regular entry via `tip_set_person_entry_v2`. Turning PDR off clears a stored PDR entry. If the ECF is larger than the PDR net, the kiosk asks the person to confirm.
- The shift-level PDR channel is removed. Prod has no money saved in it (checked). Trainee money now uses its own internal channel `PaShiftInput.trainee`, with identical math.
- Daily reconciliation counts the PDR net **before** ECF, because that's how Toast reports it. The engine pays on net − ECF.

## Feature B — Lunch: bartender & barback → SA
- Lunch only, no toggle: all bar-tier workers pool as support. That means the 6% support rate, no server→bartender cut, and an equal share of the support pool.
- Lunch bar sale: BOH takes 2.5%. The rest of the bar CC (and the bar cash) splits equally over SA, busser, expo, stock and the reclassified bar staff. The bar→support, bar→expo and tiered bar→barback cuts don't apply at lunch.
- Dinner is unchanged.
- The rule is gated by `PaRates.lunchBarAsSupport`, which defaults to on. A **finalized** period whose `rules_json` snapshot predates the rule recomputes with it off, in the calculator grid and the kiosk Earnings panel, so already-paid periods keep showing what was paid. Open periods recompute under the new logic. Nothing gets finalized.

## Tests (`npm run test:tips`, `npm run test:tip-entry`, `npm run test:meze-entry`)
- **PDR ECF reconciliation:** base 3500 (= 1000 + [2000 − 500] + 1000). Support 157.50, BOH 87.50, each server 377.50, Σ 1000.00 == pool 1000.00.
- Resolver: the secondary PDR server and the floater each get the same share as the primary (192.50). A called-off server gets $0. An ECF larger than the PDR net adds $0.
- **Lunch bar leftover:** bar CC 300 − BOH 25 = 275 ÷ 6 = 45.83. Each of SA, busser, expo, stock, bartender and barback gets 10.00 + 45.83 CC and 6.67 cash. No carve-outs. Σ 500.00 == pool 500.00.
- Lunch bartender and lunch barback each get the SA share (30) at 6%, with no bartender cut. Old snapshots keep 5% / 1.5%.
- **Regression:** 400 seeded dinner shifts and non-bar lunch shifts are byte-identical to the pre-change engine (golden fixture taken from `origin/main` 4b6805e).
- Results: tip-math 527 ✓, tip-entry 233 ✓, Meze 47 / 63 ✓. `tsc` is clean and `next build` passes. ESLint: this repo has no ESLint config on `main`, so `npm run lint` can't run. Linting the changed files with the scheduling repo's Next config finds nothing new.

Not checked in a browser: the calculator and kiosk UI need a signed-in prod session.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
