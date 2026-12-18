# Tip System — Decisions Log

Running record of tip-calculation rules and design decisions for the Sophra tip
calculator (`launcher/src/app/(app)/tips/`). Newest decisions at the top.

---

## Lunch bartender/barback → SA (Palo Alto engine, lunch block only)

**Rule.** At LUNCH, automatically (no toggle), any bar-role worker — Core bartender
AND junior/freshman barback — is treated as an SA (support). There is no bartender
or barback pool at lunch.

- Reclassify role `bartender` and `barback` → `support` for all lunch pool math.
- Server→support tip-out uses the 6% no-bartender lunch rate; NO server→bartender
  tip-out. (Net server tip-out is unchanged vs. 5%+1%.)
- The reclassified bar staff share the support pool equally, like other SAs.
- **Bar sales at lunch:** BOH takes 2.5% of bar net as usual; the ENTIRE remaining
  bar CC is split equally across the **whole support group** — SA + busser + expo +
  stock + the reclassified bartender/barback. NO bar→support (5.5%) or bar→expo
  (1.5%) or tiered bar→barback carve-outs at lunch; only BOH comes off, the rest
  goes to the group.
- **Dinner is unaffected** — keeps the existing bartender/barback pools and tiered
  bar tip-outs.

**Implementation note.** The engine already routes bar leftover to support when no
bartender works lunch, but it divides by SA-only (`wSupportOnly`); this rule needs
the divisor to be the whole support group (`wSupportPool` = support+busser+expo+
stock + reclassified bar staff), and it must suppress the dinner bar carve-outs at
lunch. Cleanest: in `computeShiftPaloAlto`, when `meal === "lunch"`, remap bartender
/barback workers to `support` and route bar leftover (`barCc − barBoh`) to the full
support-group headcount.

_Status: design approved, not yet built._

---

## Buyout mode (private company event, whole-restaurant)

**Problem.** When one company buys out the restaurant for a private event, the
tip-out uses a simplified structure, entered as one pooled event rather than
per-server sales. Confirmed against the 3/12/2026 "DINNER BUY OUT" sheet.

**Decision — a per-shift (Lunch/Dinner) manager-only "Buyout" toggle** that swaps
the shift onto a simplified engine:

- Input collapses to ONE pooled entry: Net Sale + CC Tips (+ rare cash) for the
  whole event (no per-server sales grid).
- Everyone working resolves into just **three buckets**:
  - **Kitchen (BOH):** 2.5% of net sale, taken off the top as a lump.
  - **Support pool:** 5.5% of net sale, split EQUALLY among busser + barback +
    hostess + expo + stock.
  - **Server pool:** the remaining CC tips (pool − kitchen − support), split
    EQUALLY among servers + bartenders. (Bartender is treated as a server in a
    buyout; hostess/barback are treated as support.)
- The normal Host 1% / Bartender 1.5% / Barback 0.5% per-role tip-outs are NOT
  applied in a buyout — those people just fold into the two pools.
- Cash (rare): splits equally among the server pool.
- Rates (support 5.5%, BOH 2.5%) editable in Settings; treated as flat/fixed.
- Reconciliation: support pool + kitchen lump + server pool == total CC tips.

**Golden test (3/12/2026):** net sale $32,500, CC tips $6,175 (19% gratuity).
Kitchen 2.5% = $812.50. Support 5.5% = $1,787.50 ÷ 8 (6 support + expo + stock) =
$223.44 each. Server pool = $6,175 − $1,787.50 − $812.50 = $3,575 ÷ 8 servers =
$446.88 each. Ties to the cent.

**Scope:** Palo Alto locations (per-shift toggle). Dedicated `computeShiftBuyout`
engine returning the same `PaShiftResult` / per-person payout shape so period
rollup, finalize, and the staff "my tips" view work unchanged.

_Status: planned, not implemented. See Tip-Features-Implementation-Prompt.md._

---

## PDR / Party Server — per-server dual entry (REVISED; supersedes the channel model below)

**Context.** PDR parties are rung under a shared "PDR Server" Toast account, but in
practice a single server often has BOTH regular dining-room sales and PDR sales, and
reads two separate Toast reports. The earlier "one shift-level PDR channel" model
(kept at the bottom of this entry for history) is replaced by **per-server dual
entry**, which maps 1:1 to the two Toast reports and removes manual adding.

**Decision — a per-server PDR entry, not an employee and not a shift channel:**

- The server entry modal keeps its normal **Regular · Dining Room** block (Net,
  Cash, Service Charge, CC) = the regular Toast report.
- A **PDR toggle** reveals a second **PDR · Party** block (Net, Cash, CC) = the PDR
  Toast report. Party sales are entered ONCE, by the primary server (double entry
  would double-count).
- **Event Coordinator Fee (ECF):** Toast bakes a 3% ECF into the PDR net sale. The
  PDR block has an **ECF dollar box**; the server reads the ECF amount off the
  report and the system does a **simple subtraction** — `PDR net used for tip-out =
  PDR net − ECF`. (Dollar amount, not a percentage. ECF is a fee, not sales, so it
  must leave the tip-out base; CC tips are untouched.)
- The modal shows **Net after ECF** live, plus **combined net sale** and **combined
  total tips** across both blocks for a sanity check against the two reports.
- **Floater toggle (rare):** a server with NO sales of their own who helped all
  servers; gets an equal server share like everyone else. In the math: counts in
  `wServers`, contributes no tip-out, takes an equal cut of the leftover.
- **Secondary PDR server:** on the roster, all boxes left blank, still gets an equal
  share automatically — the roster (call-off / remove) is what says who worked, so a
  blank row reads as "$0 own sales, still shares the pool," not "not entered."
- **Distribution is unchanged:** a server's PDR net (after ECF) feeds the tip-out
  base, PDR CC flows into the pool, and the leftover splits **equally among that
  shift's working servers** (partial-shift weighting still applies). This is an
  input-ergonomics + ECF change, not a change to who gets paid what.

**UI mockup:** reviewed and approved (dual-block modal, ECF box with live "Net after
ECF", combined totals, PDR + Floater toggles).

_Status: design approved, not yet built. Next: build spec for Code Mode._

---

### (Historical) earlier PDR model — single shift-level channel

Superseded by the per-server dual entry above. Original idea: treat PDR as a
non-person money channel on the shift (like `bar`), one pooled Net/CC/Cash box;
fold `pdrNet`→`serverNet`, `pdrCc`→`serverCc` in `computeShiftPaloAlto`; leftover
splits equally among the shift's servers. Dropped because it forced the data-entry
person to sum every server's PDR report by hand, and didn't handle the ECF.
