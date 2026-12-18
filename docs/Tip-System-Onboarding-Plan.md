# Tipping System Onboarding Module — Research + Build Plan

*Sophra Tip Tool (launcher app) · Draft v1 · June 2026*

---

## 1. Goal

Let any restaurant pick and configure its own tip‑distribution system through a
guided onboarding flow, instead of an engineer hand‑seeding rules per location.
Use **Meyhouse Sunnyvale** and **Meyhouse San Ramon** (currently nothing built)
as the first two locations onboarded through the new flow.

---

## 2. What already exists (don't rebuild this)

The Tip Tool lives in `launcher/src/app/(app)/tips/`. It is already **multi‑model
and per‑location** — that is the foundation the onboarding module plugs into.

**Engine selector.** `tip_rules.calc_model` picks the math engine per location:

| `calc_model` | What it does | Config it reads |
|---|---|---|
| `meze` | Weighted single pool. Per shift: `kitchen = min(netSales × kitchenPct, tips)`, the rest is split by weight — server = `serverMultiplier`, support = 1, kitchen = excluded (paid the % lump). | `kitchen_pct`, `server_multiplier`, `frequency`, `anchor`, `position_role_map` (3 roles) |
| `palo_alto` | Multi‑channel tip‑out. Servers tip out % of **their own net sales** to support/host/BOH/bartender; a separate **bar channel** tips out % of bar sales to support/barback/expo, tiered by barback headcount; CC vs cash tracked separately; reconciles to the cent. | `rate_config` (jsonb `PaRates`), `position_role_map` (9 roles), fixed bi‑weekly/Sat period |

**Data model (Supabase).**
- `tip_rules` — one row per tip‑enabled location: `location_id`, `enabled`,
  `calc_model`, `kitchen_pct`, `server_multiplier`, `frequency`, `anchor`,
  `position_role_map` (jsonb), `rate_config` (jsonb), `updated_by`.
- `tip_periods` — per‑period entry + finalized snapshot (`shifts_json`,
  `payouts_json`, `rules_json`, status open/finalized).
- Reused from the rest of the platform: `locations`, `shifts`, `positions`,
  `profiles`, `profile_locations`, `lineup_call_offs`.

**Enable flow today.** `setLocationEnabled({ locationId, enabled, calcModel })`
upserts a `tip_rules` row and, for `palo_alto`, seeds `PALO_ALTO_DEFAULT_RATES`
+ `PALO_ALTO_DEFAULT_ROLE_MAP` *only if not already configured*.

**Config UI today.** `SettingsDrawer.tsx` edits the **meze** rules only
(frequency, anchor, kitchen %, server multiplier, position→role map). There is
**no UI to edit `palo_alto` rate_config** — rates are seeded and otherwise
code‑only. Permissions gate everything: `tips.manage` (edit rules/enable),
`tips.entry`, `tips.view.all`, `tips.view.own`.

**The gap.** Enabling a location is a bare toggle that picks an engine and seeds
defaults. There is no guided experience that explains the options, captures a
restaurant's actual policy (roles, percentages, frequency, kitchen treatment),
checks legal constraints, previews the result, and then writes `tip_rules`.
That guided experience is the onboarding module.

---

## 3. Research — common US tip‑distribution systems

Full sourced research is in `Tip-Systems-Research.md` (companion file). Summary
of the models a configuration tool must be able to express. The key architectural
insight: every real policy = **a base** (what the money is computed from) × **a
split axis** (how it's divided), optionally layered.

| # | Model | Base | Split axis | Hours needed | Sales‑by‑category needed | Typical venue |
|---|---|---|---|---|---|---|
| 1 | Retained / individual | Own tips | — | No | No | Fine dining |
| 2a | Pool — equal | Pooled tips | Equal | No | No | Cafés, casual |
| 2b | Pool — by hours | Pooled tips | By hours | **Yes** | No | Casual, breweries |
| 3 | Tip‑out % of **sales** | Sales (food/alcohol/total) | Fixed % per role | Optional | **Yes** | Full‑service |
| 4 | Tip‑out % of **tips** | Server's tips | Fixed % per role | Optional | No | Full‑service |
| 5 | Points / weighted shares | Pooled tips | Points (± hours) | Often | No | Full‑service, fine dining |
| 6 | Hybrid / departmental | Mixed per pool | Mixed per pool | Often | Sometimes | Large / fine dining |
| 7 | Service charge / auto‑grat | Employer charge | %/points/hours | Sometimes | Sometimes | Fine dining, events |

**Reference defaults** the wizard can pre‑fill: bartender tip‑out 5–10% of bar
sales (or 1–2% of total); busser 1–2% of total; food runner 1–3% of food; host
0.5–1%. Of *tips*: busser 10–30%, bartender 10–20%, runner 5–10%, host 3–5%.
Points: server ≈10, bartender 8–10, runner/busser 4–5, barback 3–4, host 3–5,
BOH 2–4 (only if no tip credit). Average full‑service tip ≈19.4% (2025).

**How Sophra's two engines map onto the taxonomy:**
- `meze` ≈ Model 5 (points/weighted pool) with a Model‑3 kitchen lump (% of sales) bolted on. Server multiplier = a 2‑point system (server vs support).
- `palo_alto` ≈ Model 6 (hybrid/departmental): server‑funded Model‑3 tip‑outs (% of own sales) + a separate bar departmental channel + a BOH lump.
- Models 1, 2a, 2b, 4, and a true points table are **not yet expressible** and are the candidate new engines/config (see §6 phasing).

---

## 4. Compliance — must be enforced as validation gates, not docs

These are California restaurants, so CA rules bind (stricter than federal).

- **No tip credit in CA.** Staff get full minimum wage **plus** tips. The tool
  should never model a tipped‑minimum offset.
- **Managers / supervisors / owners can never receive from a pool** (FLSA
  §3(m)(2)(B); CA §351). Duties test / ≥20% owner. The wizard must let a role be
  marked *excluded from receiving* and block "two hats."
- **No credit‑card fee deduction from tips in CA** (Labor Code §351). If a future
  CC‑fee feature is added, hard‑disable it when `state = CA`.
- **BOH inclusion is allowed in CA** via *Etheridge* "chain of service," but the
  DLSE FAQ still frames pooling around "direct table service" — treat BOH
  inclusion as a **deliberate, flagged** choice, not a silent default. (Federally,
  BOH only if no tip credit — moot in CA.)
- **Service charges / auto‑gratuities are NOT tips.** They are employer revenue
  paid out as **wages** (W‑2, in the OT regular rate, no FICA tip credit). Model
  them as a **separate object type**, never as a flavor of "tip." CA SB 1524
  requires clear, conspicuous disclosure of the charge and its purpose.
- **Keep tips and service charges segregated** end‑to‑end (also needed for the
  2025–2028 federal "No Tax on Tips" qualified‑tip reporting).
- **CA SB 648 (eff. Jan 2026)** adds Labor Commissioner citation authority + tip
  recordkeeping requirements — the finalized `tip_periods` snapshots already give
  an audit trail; keep them immutable.

---

## 5. The onboarding module — design

A guided, per‑location wizard launched from the Tips switcher ("Set up tips for
this location") and re‑enterable from Settings. Gated on `tips.manage`. Writes a
`tip_rules` row via existing/extended server actions.

### Step 0 — Location & basics
Pick or confirm the location (e.g., *Meyhouse Sunnyvale*), confirm state = CA,
choose pay frequency + anchor (drives the period engine that already exists).

### Step 1 — Choose a system (archetype picker)
Present the taxonomy as plain‑language cards, each mapping to an engine + a
starting config. Recommended ordering for Meyhouse:

1. **"Server‑funded tip‑out (like Palo Alto)"** → `palo_alto` engine, PA defaults.
2. **"Weighted pool"** → `meze` engine (server multiplier + kitchen %).
3. **"Percentage tip‑out of sales / of tips"** → Phase‑2 engine (see §6).
4. **"Even or by‑hours pool"** → Phase‑2 engine.
5. **"Service charge / hospitality included"** → Phase‑3 separate object.

Each card shows mechanics, a one‑line numeric example, and "best for" text.

### Step 2 — Map positions to tip roles
Pull the location's scheduler `positions`. For each, assign a role from the
chosen engine's role set (meze: server/support/kitchen; PA: server, support,
expo, stock, busser, barback, bartender, host, boh). Unmapped positions resolve
to *unassigned / excluded* so they never silently dilute a pool — surface them as
a warning. Mark manager/owner positions **excluded from receiving**.

### Step 3 — Set the rates
Engine‑specific, pre‑filled with research defaults and editable:
- **meze:** kitchen % of sales, server multiplier.
- **palo_alto:** the full `PaRates` set (server→support/host/BOH/bartender,
  bar→support/expo/barback tiers). **This is net‑new UI** — today PA rates are
  code‑only. Show them as labeled % fields grouped by channel.
- Inline help text and the reference ranges from §3.

### Step 4 — Compliance check
Auto‑validate against §4 and block/flag: any role marked *receiving* that is a
manager/owner; BOH inclusion (confirm intentional); CC‑fee deduction off for CA;
service‑charge path forces the wages/disclosure track. Show a short pass/warn
checklist.

### Step 5 — Preview & reconcile
Run the chosen engine on a **sample shift** (pre‑filled or pasted real numbers)
and show the per‑role payout breakdown + the existing reconciliation check
(Σ payouts + lump == tips). This reuses `computeShift*` / `computePeriod*` — no
new math. Lets the manager sanity‑check before going live.

### Step 6 — Enable
Call `setLocationEnabled` + the save actions to write `tip_rules`, mark
`enabled = true`, and drop the manager into the live calculator for that location.

### Worked examples to ship as presets
- **Meyhouse Sunnyvale** — start as a clone of Palo Alto's `palo_alto` rates,
  then let the GM tune percentages in Step 3. Demonstrates "copy an existing
  location's system."
- **Meyhouse San Ramon** — set up as a **weighted `meze` pool** (e.g., server
  multiplier 1.5, kitchen 5%) to demonstrate a different archetype and prove the
  picker actually branches engines.

---

## 6. Data‑model changes (minimal — reuse `tip_rules`)

Most config already fits existing columns. Proposed additions:

- `tip_rules.archetype` (text) — the user‑facing system chosen in Step 1
  (`server_funded`, `weighted_pool`, `pct_of_sales`, `pct_of_tips`,
  `even_pool`, `hours_pool`, `points`, `service_charge`). Decouples the friendly
  label from the math `calc_model`.
- `tip_rules.onboarding_state` (jsonb) — wizard progress / draft so setup can be
  resumed; cleared on enable.
- `tip_rules.compliance` (jsonb) — captured answers: `state`, `tip_credit=false`,
  `boh_included`, `cc_fee_deduction=false`, manager‑excluded role list. Drives the
  Step‑4 gates and the audit trail.
- **New for Phase 2 engines** (only if/when built): a generic `pct_tipout`
  rate shape `{ role: {basis: 'food'|'alcohol'|'total'|'tips', pct} }`, and a
  `points` table `{ role: points, multiplyHours: bool }` — both live in
  `rate_config`, so no schema change, just new `calc_model` values.
- **New for Phase 3:** a separate `service_charges` concept (own table) because
  its money is **wages, not tips** — must not flow through `tip_periods`' tip
  ledger.

No change needed to `tip_periods`, `locations`, `shifts`, or `positions`.

---

## 7. Build phases

**Phase 1 — Wizard over the two existing engines (highest value, lowest risk).**
Steps 0–6 covering `meze` + `palo_alto` only. Net‑new work: the archetype picker,
the **PA rate‑editing UI** (first time rates are editable), the compliance gate
step, and the preview step (reuses existing math). Onboard Sunnyvale (PA clone)
and San Ramon (meze) as the acceptance test.

**Phase 2 — New engines to cover the rest of the taxonomy.** Add `calc_model`
values + `rate_config` shapes for: even pool, by‑hours pool (needs scheduler
hours), % of sales (needs POS sales‑by‑category), % of tips, and a true points
table. Each is additive — the wizard already branches on archetype.

**Phase 3 — Service charges / auto‑gratuity.** Separate object + wages treatment
+ SB 1524 disclosure metadata. Kept fully apart from the tip ledger.

**Cross‑cutting:** unit tests per engine mirroring the existing
`tests/pa-tip-math.test.mjs` (reconciliation to the cent); a compliance‑gate test
matrix; preserve immutability of finalized periods.

---

## 8. Open questions for the team

1. Do **Sunnyvale** and **San Ramon** already exist as `locations` rows, or does
   onboarding need a "create location" step first?
2. Should Sunnyvale literally **inherit Palo Alto's rates** as a starting point,
   or start from neutral defaults the GM fills in?
3. Are scheduler **hours** reliably captured? (Required for by‑hours pooling and
   points×hours in Phase 2.)
4. Is **POS sales split by category** (food vs alcohol) available? It gates the
   true Model‑3 "% of sales" engine.
5. Priority order for Phase‑2 engines — which archetypes do real prospects ask
   for first?
