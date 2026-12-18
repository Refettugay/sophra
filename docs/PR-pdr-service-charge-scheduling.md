**Title:** fix(tips): PDR service charge (staff mirror + migration 0075)

**Base:** `main` ← **Compare:** `fix/pdr-service-charge-and-labels`

---

Staff-view mirror of Refettugay/runsophra-launcher on the same branch. It also carries **migration 0075**, which the launcher's PDR service charge box saves through.

## Migration 0075 (written, **not applied**)
`supabase/migrations/0075_tip_pdr_service_charge.sql`, following the 0074 pattern:
- `tip_set_cell` also accepts **`pdr_sc`** for a person subject, written to `shifts[key].servers[uid].pdr.sc`. Locking, the finalized / closed / approved guards, `tip_input_audit` provenance and `tip_input_log` history are all unchanged. A $0 into a never-filled box does nothing.
- `tip_set_person_entry_v3` = v2 + `p_pdr_sc`, in one transaction. v2 is kept, so the deployed app keeps working.
- The `tip_input_audit.field` check is widened to include `pdr_sc`. No table schema changes and no rows are touched. Safe to run twice.
- Rollback: `0075_tip_pdr_service_charge.rollback.sql`.
- Tested on in-memory Postgres (PGlite) after 0065 and 0074, applied twice: **12 checks ✓**.
  - `pdr_sc` is written and audited.
  - $0 does nothing.
  - The bar channel is refused.
  - v3 writes every field and refuses a finalized period.
  - v2 still works and leaves `pdr.sc` alone.
  - After the rollback, `pdr_sc` is refused again while 0074's fields keep working.

## Engine mirror (`tip-math.ts`, `pa-resolve.ts`)
The PDR service charge pools exactly like the regular one. The engine section is byte-identical to the launcher's.

## Tests: `npm test`, 19 files, **176 ✓**
- New "PDR service charge" cases: it pools like the regular service charge, leaves the tip-out base unchanged, and reconciliation holds.
- The 400-case regression golden is still byte-identical.
- `tsc` is clean, `next build` passes, and lint is clean on the changed files.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
