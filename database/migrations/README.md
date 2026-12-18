# Migrations (changes after the snapshot)

`snapshot/` is the schema as of 2026-12-08. Every later change lands here as a pair of files, applied **in filename order after the snapshot**:

```
database/migrations/20261215120000_short_name.sql            forward
database/migrations/20261215120000_short_name.rollback.sql   undo (required)
```

Rules
1. Timestamp names (UTC `YYYYMMDDHHMMSS`), same as Supabase's own history, so the two never disagree.
2. Forward-only in production; the rollback file is for emergencies and for CI.
3. One logical change per file. Wrap in `begin; ... commit;`. Never edit an applied file; add a new one.
4. Anything touching grants must restate them (a new function is executable by `PUBLIC` unless you `revoke` it).
5. After applying to production: re-run `tools/fingerprint.sql` there, then update `database/fingerprint.json` in the **same PR**. CI fails if a fresh build (snapshot + migrations) does not match it.

`tools/build-bootstrap.mjs` already includes this folder, so CI and new clones get these changes automatically.

The folder is empty today.
