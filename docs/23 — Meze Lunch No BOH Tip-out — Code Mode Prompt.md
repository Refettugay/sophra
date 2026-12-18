# 23 — Meze Kebab Lunch: No BOH Tip-out (from Oct 17, 2026) — Code Mode Prompt

Paste everything below into Claude Code (Code Mode) on the Windows PC, in `C:\Sophra\`.

---

## The business rule (confirmed by Refet, 2026-10-29)

- **Meze Kebab LUNCH**: servers no longer tip out 5% of sales to BOH/kitchen. The kitchen lump for lunch is **0%**. The server keeps it. (Meze lunch has one person, so they keep 100% of lunch tips.)
- **Meze Kebab DINNER**: unchanged. Kitchen stays at 5% of sales.
- **Effective date**: business date **2026-10-17** or later, which is the current period Oct 17–Oct 30, 2026 and every period after it.
- **Do NOT change any earlier period.** Shifts dated before 2026-10-17 keep the 5% lunch kitchen lump. This includes the finalized periods (Sep 19–Oct 2, Oct 3–16) and the still-*open* period Sep 5–18. Those must compute exactly as they do today.
- Palo Alto, Sunnyvale and San Ramon (`calc_model = 'palo_alto'`) are not touched.

## Already done in the database (no migration needed)

`public.tip_rules`, Meze row (`location_id = d846a84b-ba61-4fb8-bf09-3b3b9490c1a3`, `calc_model = 'meze'`):
`rate_config` changed from `{}` to:

```json
{ "lunchKitchenPct": 0, "lunchKitchenPctFrom": "2026-10-17" }
```

`kitchen_pct` stays `5.00`. No `tip_periods` rows were changed, and **none should be**. Payouts for open periods are calculated live from `shifts_json`, so the current period's lunches recalculate by themselves once the code reads this setting.
To undo the setting: `update tip_rules set rate_config = rate_config - 'lunchKitchenPct' - 'lunchKitchenPctFrom' where location_id='d846a84b-ba61-4fb8-bf09-3b3b9490c1a3';`

## Code changes. Do the same in BOTH repos: `launcher` and `scheduling`

Start each repo from a fresh branch off the latest `origin/main` (`git fetch` first), e.g. `feat/meze-lunch-no-boh`.
The tip math is duplicated in two places and a parity test keeps the copies in sync:
`launcher/src/app/(app)/tips/tip-math.ts` and `scheduling/src/lib/tip-math.ts`. Keep the two copies identical.

1. **`TipRules` type**: add two optional fields:
   `lunchKitchenPct?: number | null;` and `lunchKitchenPctFrom?: string | null; // ISO date, inclusive`
2. **New helper** in tip-math:
   ```ts
   export function kitchenPctFor(rules: TipRules, date: string, meal: string): number {
     if (meal === "Lunch" && rules.lunchKitchenPct != null && rules.lunchKitchenPctFrom && date >= rules.lunchKitchenPctFrom)
       return rules.lunchKitchenPct;
     return rules.kitchenPct;
   }
   ```
3. **`computeShift(shift, rules, date)`**: add a REQUIRED `date: string` parameter, so `tsc` flags every caller. Use
   `const kitchen = Math.min((sales * kitchenPctFor(rules, date, shift.meal)) / 100, tips);`
   `computePeriod` passes `day.date`. Fix every caller `tsc` reports. Known callers: `TipCalculator.tsx` (~line 718), `src/lib/tip-earnings.ts` (~185), `scheduling/src/lib/my-tips.ts` (~374).
4. **Load the setting everywhere Meze `TipRules` are built from `tip_rules`.** Add `rate_config` to the select where it's missing, and map
   `lunchKitchenPct: rc?.lunchKitchenPct ?? null, lunchKitchenPctFrom: rc?.lunchKitchenPctFrom ?? null`. Known spots:
   - launcher `src/app/(app)/tips/actions.ts` → `fetchRules` (select currently omits `rate_config`). This also feeds `finalizePeriod`, so the finalized `rules_json` snapshot will carry the two fields from now on.
   - launcher `src/lib/tips.ts` (~line 58 row mapper)
   - launcher `src/lib/tip-entry.ts` (~line 111)
   - launcher `src/lib/tip-earnings.ts` (~line 166): for FINALIZED periods read from the snapshot (`snap.lunchKitchenPct ?? null`), NOT from live rules. Old snapshots don't have these fields, so they must fall back to `kitchenPct`. That keeps old periods unchanged.
   - scheduling `src/lib/my-tips.ts` (~line 91 live rules, ~line 271 snapshot — same snapshot rule as above)
   - `git grep -n "kitchenPct\|kitchen_pct"` in both repos to catch anything else.
5. **Labels**: `TipsApp.tsx` (~246, "Kitchen 5% · Server ×…") and `TipCalculator.tsx` (~1394, "5% sales") should say e.g. `Kitchen 5% dinner · 0% lunch (from Oct 17)` when the lunch override applies. For a Lunch shift on or after the date, the kitchen line shows $0.
6. Make sure `saveSettings` / `SettingsDrawer` do **not** wipe `rate_config` when the manager saves settings. If it writes `rate_config`, merge into it; don't overwrite it.

## Tests (add to the existing tip-math tests in both repos)

- Lunch 2026-10-17, sales 259.89, tips 38.48, one server → kitchen 0, server 38.48.
- Lunch 2026-10-16, same numbers → kitchen 12.99 (5%), unchanged.
- Dinner 2026-10-17 → kitchen 5% (unchanged).
- Rules without the new fields (old snapshot) → lunch 5% for any date.
- The parity test between the two `tip-math.ts` copies still passes.
Run `npx tsc --noEmit` and the test suite in both repos.

## Check the live app after deploying (deploy the usual way)

Meze Kebab, period **Oct 17–30, 2026**. Lunch entries so far, all worked by Deniz Taha Adibeke:

| Date | Sales | Tips | BOH before | BOH after |
|---|---|---|---|---|
| Oct 17 | 259.89 | 38.48 | 12.99 | 0 |
| Oct 18 | 245.46 | 19.92 | 12.27 | 0 |
| Oct 20 | 66.67 | 11.30 | 3.33 | 0 |
| Oct 21 | 14.93 | 0.00 | 0.00 | 0 |
| Oct 22 | 208.98 | 15.77 | 10.45 | 0 |
| Oct 23 | 691.74 | 47.42 | 34.59 | 0 |
| Oct 29 | 324.66 | 51.97 | 16.23 | 0 |
| **Total** | **1,812.33** | **184.86** | **89.87** | **0** |

- Lunch BOH for the period: **$89.87 → $0**. Deniz's lunch tips: **$94.99 → $184.86** (+$89.87).
- Dinner BOH for the period: **unchanged**.
- Earlier periods must show the same kitchen totals as before:
  Sep 5–18 = **$1,505.20**, Sep 19–Oct 2 = **$1,548.30**, Oct 3–16 = **$1,738.23**.
- Staff "My Tips" (schedule app) for Deniz shows the higher lunch amounts for Oct 17 onward.

Commit with a clear message, push, and open/merge PRs as usual.
