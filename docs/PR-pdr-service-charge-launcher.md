**Title:** fix(tips): PDR service charge box + "Regular tips" labels

**Base:** `main` ← **Compare:** `fix/pdr-service-charge-and-labels`

---

Follow-up to the PDR per-server dual entry (Refettugay/runsophra-launcher#11). Mirror and migration: Refettugay/shift-scheduler on the same branch name (**migration 0075**).

> ⚠️ **Apply migration 0075 to prod before merging.** Before 0075 is applied:
> - In the calculator, the PDR service charge box is refused and goes back to its stored value.
> - On the kiosk, a PDR entry with no service charge still saves through v2.
> - On the kiosk, a PDR entry with a service charge shows "PDR entries can't be saved yet — ask a manager."
>
> Everything else works either way.

## What changes
- **PDR · Party block gets a Service charge box** in both the manager calculator (manager-gated) and the staff kiosk. The block now mirrors the Regular block: Net sale (incl. ECF), Event coordinator fee, Cash tips, Service charge, Regular tips.
- **Engine:** `PaPdr.scTips` joins the CC pool exactly like the regular service charge. It is never part of the tip-out base, and the ECF still comes off the PDR net only. `servers[uid].pdr.sc` is optional and defaults to $0. A PDR entry saved before this change has no `scTips` key, so it computes identically.
- **Totals:** the grid's "To the pool", combined tips, the reconciliation card's service charge, and the entered totals now include the PDR service charge. Trainee PDR service charge folds in the same way.
- **Kiosk save** uses `tip_set_person_entry_v3`, from migration 0075, which saves the regular entry, the PDR entry (incl. service charge), the flag and the note in one transaction. If v3 isn't there yet and the entry has no PDR service charge, it falls back to v2.
- **Labels:** "CC tips" / "Credit card tips" becomes **"Regular tips"** in both blocks, in the calculator and the kiosk. Each block reads Cash tips, Service charge, Regular tips, matching Toast. The kiosk "Total tips" helper now reads "(cash + service charge + regular tips)". The audit log labels are updated too, and `pdr_sc` gets "PDR service charge". The Meze Kebab kiosk labels are not changed.

## Tests
- `npm run test:tips`: **540 ✓**. New "PDR service charge" section:
  ```
  pool 1250.00 (300 + 400 + 250 SC + 300) · support 157.50 · BOH 87.50 · A 502.50 · B 502.50 · Σ 1250.00 == pool 1250.00
  ```
  - The PDR service charge pools exactly like the regular one, with an identical payout.
  - The tip-out base is unchanged.
  - The resolver passes `pdr.sc` through, and a 0074-era entry carries no `scTips` key.
  - `enteredSc` includes the PDR service charge.
  - Reconciliation holds.
- **Regression:** the 400-case golden is still byte-identical to the pre-PDR engine.
- `npm run test:tip-entry`: 233 ✓. `npm run test:meze-entry`: 47 / 63 ✓.
- `tsc` is clean and `next build` passes. Linting the changed files with the scheduling repo's config finds nothing new (only the 4 findings already on `main`).

🤖 Generated with [Claude Code](https://claude.com/claude-code)
