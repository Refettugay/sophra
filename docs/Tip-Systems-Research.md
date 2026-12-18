# US Tip‑Distribution Systems — Research Reference

*Companion to Tip‑System‑Onboarding‑Plan.md · June 2026*

Core idea: every real policy = **a base** (own tips / pooled tips / % of sales /
% of tips / a service charge) × **a split axis** (equal / by‑hours / by‑points /
fixed‑% per role), optionally layered (a pool that then tips out, or departmental
sub‑pools).

## The seven models

**1. Retained / individual.** Each earner keeps 100% of their own tips. No hours
needed. Strongest individual incentive; widens pay gaps. Fine dining, career
servers.

**2. Tip pooling.** All tips pooled, then redistributed.
- *2a Equal:* pool ÷ headcount. Cafés, casual.
- *2b By hours:* pool ÷ total hours = per‑hour rate × each person's hours.
  Example: $75 pool, 20 total hours → $3.75/hr. **Requires hours.**

**3. Tip‑out % of SALES.** Server owes a fixed % of *sales* to each support role,
split by category (food / alcohol / total) — independent of tips received.
Typical: bartender 5–10% of bar sales, busser 1–2% of total, runner 1–3% of food,
host 0.5–1%. Risk: server owes even when stiffed. **Requires POS sales by
category.**

**4. Tip‑out % of TIPS.** Server gives a fixed % of *actual tips* to each support
role. Simpler — no sales split. Typical: busser 10–30%, bartender 10–20%, runner
5–10%, host 3–5%. Empty‑role rule: share stays with the earner.

**5. Points / weighted shares.** Each role gets a point weight; pool ÷ total
points = $/point × each person's points. Critical flag: **multiply by hours?**
(point‑hours is the common software default). Typical points: server ~10,
bartender 8–10, runner/busser 4–5, barback 3–4, host 3–5, BOH 2–4. Empty‑role
rule: redistributes to other receivers.

**6. Hybrid / departmental.** Multiple pools (FOH dining / bar / BOH) and/or
layered tip‑out + pooling. Most flexible, most complex. The cleanest real‑world
schema to model after is **Restaurant365 "Tip Automation Rules"**: each rule = one
pool with a *contributor* definition (sales% or tips%, source jobs, %) feeding a
*receiver* definition (eligible jobs, split = even/hours/points/%) + back‑up
behavior when a receiver group is empty.

**7. Service charge / auto‑gratuity.** A mandatory charge (18–22%) or large‑party
auto‑grat. **Not a tip** — employer revenue paid out as **wages**. Can lawfully go
to BOH, management, benefits, or be partly retained. Model as a **separate object
type**: tax/OT/eligibility all differ from tips.

## Compliance (federal + California)

| Issue | Federal | California |
|---|---|---|
| Tip credit | Allowed ($2.13 cash / $5.12 credit) | **Not allowed** — full min wage + tips |
| BOH in pool | Only if no tip credit taken | Allowed via *Etheridge* chain of service (DLSE FAQ unupdated → flag it) |
| Managers/supervisors/owners receiving | Prohibited (duties test; ≥20% owner) | Prohibited (§351) |
| CC fee deducted from tips | Allowed (proportionate, not below min wage) | **Prohibited** |
| Service charge = tip? | No — wages; in OT regular rate; no FICA tip credit | No — wages; disclosure required (SB 1524); local ordinances may compel distribution |

Other: distribute pooled tips by the regular payday; keep tips vs service charges
segregated (federal "No Tax on Tips" deduction 2025–2028 excludes service
charges); CA **SB 648** (Jan 2026) adds tip‑theft penalties + recordkeeping; CA
min wage $16.90 (2026), fast‑food $20.

## Key sources

- 7shifts: tipping‑out guide; tip pooling vs sharing; tip‑calculation formulas
- Toast: tip‑out; tip pooling; points & percentages; common tip policies
- Restaurant365: Tip Automation Rules docs; tip distribution guide
- Homebase: tipping out; Kickfin / Push / Sling tip calculators
- DOL Fact Sheets #15, #15b; 29 CFR 531.52 / 531.55; 2020 + 2024 Tip Final Rules
- IRS Rev. Rul. 2012‑18; FICA tip credit (§45B); One Big Beautiful Bill Act (2025)
- CA DLSE tips FAQ; Labor Code §351; SB 1524, SB 478, SB 648; CA DIR min wage
- 5th Cir. *Restaurant Law Center v. DOL* (80/20 vacated); *Etheridge v. Reins*;
  *Leighton v. Old Heidelberg*; *Compere v. Nusret*
