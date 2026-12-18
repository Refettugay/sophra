# Implementation Prompt — Palo Alto Tip Calculator (new per-location calc model)

> Hand this to the coding agent working in the Sophra repos. It implements the
> **Palo Alto** tip system in the existing Tips tool. Palo Alto's math is
> **completely different** from Meze Kebab. Treat "calculation model" as a
> per-location concept so Meze, Palo Alto, Sunnyvale, and San Ramon can each
> compute differently.
>
> **Source-of-truth note:** the owner's stated rules (below) are authoritative.
> The reference workbook `Meyhouse Palo Alto Tip Excel Sheet.xlsx` matches these
> rules on the server side exactly, but its bar tip-out formulas have two known
> deviations from the intended rules — see §2.7. Implement the **rules**, not the
> sheet's formulas, where they differ.

---

## 0. Goal & guardrails

- Add a **second tip calculation model** ("Palo Alto model") alongside the
  existing Meze model. The location dropdown already lists Palo Alto / Sunnyvale
  / San Ramon with **Enable** buttons; enabling Palo Alto must light up *its*
  model, not Meze's.
- **Do not change Meze Kebab's behavior or numbers.** Meze stays on the current
  `kitchen_pct` / `server_multiplier` weighted-pool engine. Everything you add is
  additive and gated behind the location's calc model.
- **Scope now = Palo Alto only.** Sunnyvale and San Ramon come later, but the
  design must make adding them cheap. Introduce an explicit `calc_model`
  discriminator on the location's tip config and branch the engine on it.
  **Do not hardcode "Palo Alto"** in the math — drive everything from config +
  editable rate rows.
- The launcher owns the manager calculator (`launcher/src/app/(app)/tips`). The
  scheduling app owns the staff self-view and keeps a **verbatim mirror** of the
  tip math (`scheduling/src/lib/tip-math.ts`). Keep both copies in sync.

## 1. Existing architecture (read before coding)

- **DB** (Supabase, scheduling/supabase/migrations): `tip_rules` (one row per
  tip-enabled location: `kitchen_pct`, `server_multiplier`, `frequency`,
  `anchor`, `position_role_map`), `tip_position_class` (dormant), `tip_periods`
  (open/finalized periods with `rules_json` / `roster_json` / `shifts_json` /
  `payouts_json` snapshots). Permissions live in the cross-app system
  (`profile_app_access` + `profile_feature_overrides`, app namespace `TIPS`,
  keys `tips.access/entry/manage/view.all/view.own` — migration 0040).
- **Math**: `launcher/src/app/(app)/tips/tip-math.ts` (source of truth) and
  `scheduling/src/lib/tip-math.ts` (mirror). Pure functions: `computeShift`,
  `computePeriod`, plus the period engine (`periodAt`, `resolvePeriod`, etc.).
- **UI**: launcher `TipCalculator.tsx`, `SettingsDrawer.tsx`, `HistoryView.tsx`,
  `actions.ts`, `tips-client.ts`; scheduling `my-shifts` + `my-tips`.
- **Staff/roles** come from the Schedule; roles are derived per position via
  `position_role_map`. **Palo Alto pulls staff from the Schedule too** (owner
  confirmed) — so extend the role enum and the position→role map to cover Palo
  Alto's larger bucket set (§2.3).

## 2. Palo Alto calculation model (full spec — authoritative)

### 2.1 Period & shift shape
- **Bi-weekly**, **Saturday-anchored** (`frequency='biweekly'`, `anchor=6`), 14 days.
- **Two shifts per day**: **Lunch** and **Dinner**, computed **independently**.

### 2.2 Per-shift inputs
For each **server** on the shift: `net_sale`, `cash_tips`, `cc_tips`.
Plus one **BAR channel**: `net_sale`, `cash_tips`, `cc_tips` (a separate
sales/tips stream, not a server). Plus the **staff working the shift**, resolved
from the Schedule into the role buckets in §2.3.

### 2.3 Roles & the "support group"
Buckets: `SERVER`, `SUPPORT`, `EXPO`, `STOCK` (stocker), `BUSSER`, `BARBACK`,
`BARTENDER`, `HOST`, `BOH` (kitchen).

The **support group** = **Support + Expo + Stock + Busser + Barback**. All
members of the support group **share the support pool equally** (pool ÷ headcount
of everyone in those five buckets present on the shift). On top of that equal
base share:
- **Expo** also receives the bar→expo tip-out (extra).
- **Barback** also receives the bar→barback tip-out (extra).

`HOST`, `BARTENDER`, `SERVER` are their own pools. `BOH` is a single kitchen lump
(no per-person split inside the tool, same as Meze's kitchen).

### 2.4 Rate config (editable per location)

**Server tip-outs — % of each server's own `net_sale`:**
| To | Rate | Condition |
|---|---|---|
| Support pool | **5%** | **6% if no bartender** works the shift |
| Host | **1%** | only if a host works the shift |
| BOH (kitchen) | **2.5%** | always |
| Bartender | **1%** | **1.5% if no barback** works the shift; only if a bartender works |
| Barback (direct) | **0%** | barbacks are funded via the support pool + bar→barback |

**Bar tip-outs — % of the BAR channel's `net_sale`, tiered by # barbacks on shift:**
| # barbacks | → Support pool | → Barback | → Expo |
|---|---|---|---|
| 0 | 5.5% | 0% | 1.5% |
| 1 | 2.5% | 3.0% | 1.5% |
| 2 | 4.0% | 5.5% | 1.5% |
| 3 | 7.5% | 4.5% | 1.5% |

(The bar→support amount flows **into the shared support pool**; bar→expo and
bar→barback are **targeted extras** to expo/barback respectively. Several rates
are conditional/tiered on who works — keep this config-driven, never hardcoded.)

### 2.5 Algorithm (per shift)
1. **Pool = credit-card tips only.** Server CC tips form the server pool; the BAR
   channel pools its own CC tips. Cash is handled separately (§2.6).
2. **Server tip-outs** = each server's `net_sale` × the §2.4 server rates
   (support / host / boh / bartender). Sum across servers to get each pool's
   server-funded portion.
3. **Bar tip-outs** = BAR `net_sale` × the §2.4 tiered bar rates →
   `bar_support`, `bar_barback`, `bar_expo`. The bartender(s) **keep the
   remaining bar CC** = bar CC − (bar_support + bar_barback + bar_expo).
4. **Support pool** = (Σ server support tip-outs) + `bar_support`. **Base share =
   support pool ÷ support-group headcount** (Support+Expo+Stock+Busser+Barback).
   - Support / Stock / Busser person = base share.
   - Expo person = base share + `bar_expo` ÷ (# expo).
   - Barback person = base share + `bar_barback` ÷ (# barback).
5. **Host** = (Σ server host tip-outs) ÷ (# hosts).
6. **BOH** = Σ server BOH tip-outs → kitchen lump.
7. **Bartender** = [(Σ server bartender tip-outs) + remaining bar CC] ÷ (# bartenders).
8. **Server remaining (each)** = (Σ server CC − Σ all server tip-outs) ÷
   (# servers). **Equal per server, no weighting by individual sales** (owner
   confirmed).
9. **Reconciliation:** Σ all per-person CC payouts + BOH lump must equal the
   total CC pool for the shift.

### 2.6 Cash tips (kept fully separate from CC)
- **Entered daily, per server** (and per bar) — staff differ each day, so cash
  cannot be a period-level total.
- **Server cash** is pooled and **split equally among the servers on that shift**;
  **bar cash** is split equally among the **bartenders** on that shift.
- Amounts **accumulate per person across the period** and are **distributed at
  period end in an envelope — NOT with the paycheck.** So cash payout is a
  distinct line from the CC payout: the system must track each person's
  accumulated cash separately and present it as a period-end cash-to-hand figure.
- Cash is **not** tipped out to support/BOH/etc.

### 2.7 Known deviations: rules vs. the reference workbook ⚠️
The new engine must follow §2.1–2.6. The Excel sheet diverges in two ways on the
**bar** side (server-side numbers in the sheet already match the rules exactly):
1. The sheet hardcodes **bar→support at a flat 5.5%** instead of the tiered
   5.5/2.5/4/7.5% in §2.4.
2. The sheet shares the bar→support amount among **Support+Expo+Stock only**
   (excludes barbacks), whereas the rule puts bar→support **into the shared
   support pool** that barbacks also draw from.

Because of this, for any shift with bar activity **the new system's
support/expo/barback/bartender payouts will differ from the old sheet.** This is
expected (the sheet has the bug; the rules are correct) — but call it out to the
owner before go-live. **Owner sign-off needed (see §5, item 1).**

## 3. Required changes

1. **Schema (new migration, additive & idempotent, after 0040):**
   - Add `calc_model text not null default 'meze'` to `tip_rules`, CHECK allowing
     `'meze'` and `'palo_alto'` (extensible for Sunnyvale/San Ramon later).
   - Store the Palo Alto rate set (§2.4) in a structured, validated `rate_config`
     (jsonb or typed columns) so it's editable per location.
   - Extend the role enum / `position_role_map` to cover the §2.3 buckets.
   - Extend the `tip_periods` snapshot shape to hold two shifts/day, the bar
     channel, per-person role-bucketed CC amounts, **and the separate cash
     ledger**. Keep finalized Meze periods byte-for-byte unchanged.
   - **Seed**: Meze → `calc_model='meze'`. The Palo Alto **Enable** button
     inserts its `tip_rules` row with `calc_model='palo_alto'` + default rates.
2. **Calc engine:** add `computeShiftPaloAlto` / `computePeriodPaloAlto` (or a
   model-dispatched `computeShift(model, …)`). Keep Meze's functions intact.
   Mirror verbatim into `scheduling/src/lib/tip-math.ts`.
3. **Manager UI (launcher):** when the active location's `calc_model` is
   `palo_alto`, render the Palo Alto calculator — two shifts/day, per-server
   net/cash/cc inputs, the bar channel, schedule-resolved staff in the §2.3
   buckets (with pin-override like Meze), the **separate cash ledger** (per-day
   entry, per-person period accumulation, envelope payout), and the TOTALS
   report (Server / Support / Bar / Host totals + BOH lump). `SettingsDrawer`
   edits the §2.4 rates for the location.
4. **Staff self-view (scheduling):** My Shifts per-day amount + My Tips
   per-period screen reflect the Palo Alto math for Palo Alto staff, showing CC
   (paycheck) and cash (envelope) separately.
5. **Permissions / enable flow:** reuse the existing `TIPS` feature keys and the
   Enable→insert-`tip_rules`-row pattern. No new permission namespace.

## 4. Validation / acceptance criteria

**Golden test — Sat1 Dinner**, computed under §2 rules (verified to reconcile):

Inputs — Servers (net sale, CC tip): Mert Tepebas (3609, 695.58), Sumit Baas
(5128, 1130.45), Mahmut (3588, 711.95), Nelly (2059, 499.74), Busra (3650,
757.11), Leyla (2781, 563.55), Randy (5636, 1189.48). BAR (net 2136, CC 436.61).
Cash: Mert 26 + Mahmut 17 = 43 total. Staff: Support = Zeki, Ferhat, Mert Engul,
Juan, Sezer; Stock = Hakan; Expo = Ersin; Barback = Can Cansu, Onur; Bartender =
Noelia; Host = Micah. (bartender present → support 5%; barback count 2 → tier 2.)
Total CC pool = **5984.47**.

Expected per-person (CC, via paycheck):
- Each **server**: **433.57** (+ cash 6.14 each, via envelope)
- **Support & Stock** (Zeki, Ferhat, Mert Engul, Juan, Sezer, Hakan): **156.44** each
- **Expo** (Ersin): **188.48**
- **Barback** (Can Cansu, Onur): **215.18** each
- **Host** (Micah): **264.51**
- **Bartender** (Noelia): **466.16**
- **BOH** kitchen lump: **661.28**
- Reconciliation: all CC payouts + BOH lump = **5984.47** ✓

> Note: the raw workbook shows support 163.73 / expo 195.77 / barback 205.69 /
> bartender 380.72 for this shift because of the §2.7 bar-formula deviations. The
> golden numbers above (rule-correct) are the target. Keep a second fixture
> matching the sheet's numbers only if the owner decides to preserve the old
> behavior (§5 item 1).

Also: validate a full day (Lunch + Dinner) and the TOTALS rollup; unit-test the
conditional/tiered branches (no-bartender → 6% support; no-barback → 1.5%
bartender; 0/1/2/3 barback tiers); and regression-test that **Meze numbers are
unchanged**.

## 5. Open items

1. **⚠️ Confirm bar tip-out behavior (§2.7).** The new engine will pay
   support/expo/barback/bartender differently from the old sheet on bar shifts
   (tiered bar→support + barbacks sharing it). Owner to confirm the rules are
   correct and the sheet had bugs — **payout-affecting, needs sign-off.**
2. **Sunnyvale / San Ramon** — deferred. Keep `calc_model` and `rate_config`
   extensible; do not build them yet.

### Resolved (owner-confirmed)
- Staff pulled from the **Schedule** (positions → role buckets), not free entry.
- **Position → role map (Palo Alto):** Server→`server`, SA (Server Assistant)→
  `support`, Stocker→`stock`, Expo→`expo`, **Bartender Core→`bartender`**,
  **Bartender Junior & Freshman→`barback`**, Hostess→`host`, Kitchen→`boh` (lump).
  Only **Core** is the bartender bucket; **Junior/Freshman are barbacks**, so the
  bar tip-out tier (0/1/2/3) is driven by the Junior+Freshman headcount. Unmapped
  positions must be **excluded, not defaulted to support.** (See the role-mapping
  fix prompt.)
- Servers split the leftover CC pool **equally by headcount** (no sales weighting).
- Support + Expo + Stock + Busser + Barback **share the support pool equally**;
  expo and barback get bar extras on top.
- Bar tiers key off the **number of barbacks** on the shift.
- **Cash**: entered daily per server/bar, split equally (servers / bartenders),
  accumulated per person, **paid out at period end by envelope, not paycheck.**
