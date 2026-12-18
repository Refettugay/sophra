# Fix Prompt — Palo Alto Tips: every staffer resolves to "Support"

> For Code Mode. Companion to `palo-alto-tips-implementation-prompt.md`. Fixes the
> bug where the Palo Alto calculator shows **everyone as "Auto (Support)"** instead
> of their real role bucket.

## Root cause

Enabling Palo Alto seeds the **rate config** but **never seeds a
`position_role_map`**. In `launcher/src/app/(app)/tips/actions.ts`,
`setLocationEnabled()` writes `rate_config = PALO_ALTO_DEFAULT_RATES` for
`calc_model='palo_alto'` but sets no `position_role_map`, so it stays `{}`.

Role derivation then falls through to the default for every position
(`pa-types.ts:129`):

```ts
return { role: positionRoleMap[position] ?? defaultRole, pinned: false }; // defaultRole = "support"
```

Empty map → every position becomes `"support"` → the screenshot. (Meze works only
because its map was seeded long ago in migration `0039`.)

A second, related risk: that `?? "support"` fallback means **any unmapped
position silently joins the support pool** and dilutes the SAs/Stockers/Expos —
including a Kitchen position, which must never share tips.

## Confirmed Palo Alto position → role map (authoritative)

| Schedule position | Role bucket | Notes |
|---|---|---|
| Server | `server` | |
| SA (Server Assistant) | `support` | PA's name for busser; the base support-group member |
| Stocker | `stock` | support group |
| Expo | `expo` | support group + bar→expo extra |
| Bartender Core | `bartender` | gets server→bartender tip-out + bar leftover CC; ~always exactly 1 |
| Bartender Junior | `barback` | functionally a barback in the tip model |
| Bartender Freshman | `barback` | same as Junior |
| Hostess | `host` | |
| Kitchen | `boh` | **lump only** — computed from server sales, never split to individuals |

**Critical correctness notes (these reshape an earlier assumption):**
- **Bartender Junior/Freshman are the `barback` role, not `bartender`.** Only
  **Bartender Core** is the `bartender` bucket.
- Therefore the **barback headcount that drives the tiered bar tip-outs**
  (0/1/2/3 → bar→support 5.5/2.5/4/7.5%, bar→barback 0/3/5.5/4.5%, bar→expo 1.5%)
  is the **number of Junior+Freshman working the shift** (typically 1 slow / 2
  busy). `barback` is an active role at PA — not unused.
- **Kitchen → `boh` is a lump**, not a per-person payout. Kitchen staff presence
  must not add anyone to a pool, and the BOH amount (Σ server net × 2.5%) is
  reported as a single total handed to the company.

Sanity check vs the workbook (Sat1 Dinner): Bartender = Noelia (1 Core), Barback =
Can Cansu + Onur (2 Junior/Freshman) → tier 2. Matches.

## Tasks

1. **Add a default role-map constant.** In the file that exports
   `PALO_ALTO_DEFAULT_RATES` (`launcher/src/lib/tips.ts` or wherever it lives),
   add `PALO_ALTO_DEFAULT_ROLE_MAP: Record<string, PaRole>` with the table above
   (exact position strings, incl. all three bartender tiers and `Kitchen`).
2. **Seed it on enable.** In `setLocationEnabled()`, mirror the rate-config
   pattern: when `calcModel === 'palo_alto'` and the row has no `position_role_map`
   (empty/null), set `row.position_role_map = PALO_ALTO_DEFAULT_ROLE_MAP`. Don't
   clobber a non-empty existing map.
3. **Backfill the live row (migration 0042).** Additive + idempotent: set
   `position_role_map` to the default for the Palo Alto location where
   `calc_model='palo_alto'` and the map is currently empty (`'{}'::jsonb`). Do not
   touch Meze or any non-empty map.
4. **Make the unmapped fallback safe.** Stop defaulting unmapped positions to
   `support`. Resolve them to an explicit **unassigned / excluded** state that is
   left out of *all* pools and headcounts, and surface them in Settings as
   "needs a role." Update `resolvePaShift` (`pa-types.ts`), the row rendering in
   `PaloAltoCalculator.tsx`, and the unmapped-position detection in `TipsApp.tsx`
   (currently Meze-only around lines 96/104).
5. **Palo-Alto-aware Settings editor.** `SettingsDrawer.tsx` + `saveSettings`
   currently only offer the Meze roles (`server|support|kitchen`). For
   `calc_model='palo_alto'`, let the manager assign each schedule position to any
   of the 9 `PA_ROLES` and persist a `Record<string, PaRole>` (extend
   `saveSettings` or add a `savePaSettings` action). This is the durable way to
   handle positions added later.

## Validation

- Reopen Palo Alto after the fix: each person shows their correct bucket — Server→Server,
  SA→Support, Stocker→Stock, Expo→Expo, Bartender Core→Bartender, Bartender
  Junior/Freshman→Barback, Hostess→Host, Kitchen→BOH. **No one defaults to Support.**
- Add a unit test: the default map resolves every PA position to the table above,
  and an unknown position resolves to **excluded (not support)**.
- Verify `computeShiftPaloAlto` derives the bar tip-out tier from the **count of
  `barback`-role workers** (Junior+Freshman), and that `boh` is a lump excluded
  from per-person distribution and from the support pool/headcount.
- Re-run the Sat1 Dinner golden test from the implementation prompt — outputs
  unchanged and reconcile to **5984.47**.
- Regression: Meze numbers and finalized periods unchanged.
