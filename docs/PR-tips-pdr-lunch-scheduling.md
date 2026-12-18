**Title:** feat(tips): PDR per-server dual entry + ECF, and lunch bar staff pooled as SA (staff mirror + migration 0074)

**Base:** `main` ← **Compare:** `feat/tips-pdr-dualentry-and-lunch-sa`
https://github.com/Refettugay/shift-scheduler/compare/main...feat/tips-pdr-dualentry-and-lunch-sa?expand=1

---

This is the staff-view mirror of Refettugay/runsophra-launcher on the same branch (`docs/Tip-Features-Implementation-Prompt-2.md`). It also carries the DB function change that the launcher's PDR boxes save through.

## Migration 0074 (written, **not applied**)
`supabase/migrations/0074_tip_pdr_per_server.sql`:
- `tip_set_cell` now also accepts `pdr_net`, `pdr_cash`, `pdr_cc` and `pdr_ecf` for a **person** subject. They're written to `shifts[key].servers[uid].pdr.*`. Locking, the finalized / closed / approved guards, `tip_input_audit` provenance and `tip_input_log` history all work the same as before. A $0 into a PDR box that was never filled does nothing.
- `tip_set_person_entry_v2`: the kiosk's atomic save, covering the regular money, the four PDR cells, the flag and the note. The old `tip_set_person_entry` is unchanged, so the currently deployed app keeps working.
- The `tip_input_audit.field` check is widened. No table schema changes and no rows are touched.
- Tested on in-memory Postgres (PGlite) with stub tables, 24 checks: PDR writes plus audit and corrections, the no-op on $0, the guards, v2 atomicity and its finalized refusal, clearing PDR when it's switched off, the old function still working, and the rollback.
- Rollback: `0074_tip_pdr_per_server.rollback.sql`.

## Engine mirror (`tip-math.ts`, `pa-resolve.ts`, `my-tips.ts`)
- The Palo Alto engine section is byte-identical to the launcher's.
- Includes the PDR dual entry + ECF and the lunch bartender/barback → SA rule. The shift-level PDR channel is replaced by the internal `trainee` channel.
- My Tips recomputes a finalized period with `paRatesFromSnapshot`, so a period paid before the lunch rule still shows what was paid.

## Tests (`npm test`): 19 files, 174 tests ✓
- New `src/lib/tip-math.pdr-lunch.test.ts` covers:
  - PDR ECF reconciliation
  - The resolver's equal split for primary, secondary and floater, with a called-off server getting $0
  - Lunch bartender and barback paid as SA, and the lunch bar leftover split across the whole support group
  - Old finalized snapshots
  - Dinner unchanged
  - A 400-case golden fixture proving byte-identical output from the pre-change engine
- The workbook test's "prior behaviour" case now pins the old lunch rule with `paRatesFromSnapshot({})`.
- `tsc` is clean and `next build` passes. ESLint finds nothing in the changed files. The 22 repo-wide errors are all in files this PR doesn't touch.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
