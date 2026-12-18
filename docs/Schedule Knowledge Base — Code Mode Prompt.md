# Build a Schedule Knowledge Base — Code Mode Prompt

> Paste this whole document into Claude Code. Read end-to-end before writing code. Ask me anything ambiguous before starting.

---

## Goal

I need you to build a **knowledge base** for my restaurant schedule so the lineup generator (and any future tool) can understand my schedule without me having to type in every employee, role, code, and color manually.

Output: a small set of **JSON config files** + **a Python module** that exposes typed accessors. Once built, every other tool reads from these instead of hard-coding employee names or guessing.

---

## 1. What to extract / capture

You'll learn this from:
1. My master schedule file: `C:\Users\refet\OneDrive\Desktop\AI Projects\Scheduler Reader\Schedule (for AI).xlsx`
2. The reference docs (this prompt + earlier ones in the same folder)
3. Me — when you ask follow-up questions.

What the knowledge base must contain:

### A. Staff catalog
Every employee that appears in the schedule, with:
- **Canonical name** (string, exact match against schedule cells)
- **Default location** (`PA`, `SV`, or `BOTH` if regularly works at both)
- **Default role per shift type** (`lunch` and `dinner` may differ)
- **Bartender tier** (only for bartenders): `Core` / `Junior` / `Freshman`
- **Aliases** (other names they appear under in the schedule, e.g., `Merve K.` for `Merve Kozlu`, `Juan Alma.` with the period)
- **Notes** (free-text — e.g., "junior bartender, helps with stocking at SV")
- **Status** (`active`, `inactive`/`hidden`, `placeholder`/`pg 2`)

### B. Codes dictionary
Every text code that can appear in an `in` cell, with:
- **Code string** (e.g., `D`, `L`, `D-OC`, `D-CORE BAR`)
- **Meaning** (Dinner, Lunch, On-call, etc.)
- **Implied role** (when the code itself names the role, e.g., `D-EXPO` → Expo)
- **Notes**

### C. Color dictionary
Every meaningful fill color on `in` cells, with:
- **Hex** (`FFC000`, `000000`, etc.)
- **Meaning** (Orange = working at bar; Black = requested day off; etc.)
- **Override behavior** (e.g., orange overrides any text code → role becomes Bartender)

### D. Schedule layout map
The exact column ranges per location, day-of-week column mapping, row offsets for `time` and `sch/actual` rows.

### E. Cross-location relationships
Which employees regularly work both PA and SV in a single day, and which side is their lunch vs. dinner.

---

## 2. How to do the extraction

**Don't ask me to type the staff list.** You have the schedule file. Open all week-tabs you can find (e.g., `04.13 - 04.19`, `04.20 - 04.26`, `04.27 - 05.03`, `05.04 - 05.10`) and:

1. **Scan all employee rows** (start at row 7, name column = A for PA, T for SV, AM for Meze Kebab — but skip Meze).
2. **Collect every distinct name** across all weeks.
3. **For each name, infer the most-common role** by looking at the codes used across weeks:
   - If `D-CORE BAR` appears for them → Bartender Core
   - If `D-EXPO` → Expo
   - If only `D` / `L` / `D-OC` (with no role suffix) → infer from cell color (orange → Bartender) or fall back to "ask user"
   - If `Reciever` → Receiver
4. **Detect cross-location workers:** check if the same name appears in both PA (col A) and SV (col T) blocks of the same week.
5. **Detect bartender tier** by which BAR code dominates: `CORE > Junior > Freshman`.
6. **Show me the inferred catalog** — let me confirm/edit before saving.

For names you cannot infer with confidence, mark them as `role: "UNKNOWN"` and show me a list of "please confirm these" at the end.

---

## 3. Schedule layout reference (verified)

### Workbook structure
Each week is a sheet, named `MM.DD - MM.DD` (e.g., `04.27 - 05.03`).
There's also a `TEST2` tab — ignore it.

### Column blocks per week tab
| Block | Name col | Total Hrs col | Range |
|---|---|---|---|
| Palo Alto | A | P | A–R |
| Sunnyvale | T | AI | T–AK |
| Meze Kebab | AM | BB | AM–BC (skip — not for lineup) |

### Day-of-week column map (for `in` / `out`)
| Day | PA `in` | PA `out` | SV `in` | SV `out` | MK `in` | MK `out` |
|---|---|---|---|---|---|---|
| MON | B | C | U | V | AN | AO |
| TUE | D | E | W | X | AP | AQ |
| WED | F | G | Y | Z | AR | AS |
| THUR | H | I | AA | AB | AT | AU |
| FRI | J | K | AC | AD | AV | AW |
| SAT | L | M | AE | AF | AX | AY |
| SUN | N | O | AG | AH | AZ | BA |

### Row offsets per employee
For each employee at row `r`:
- Row `r`: name (col A or T) + per-day codes
- Row `r+1`: literal text `time` in col A/T + actual start times per day (post-break time)
- Row `r+2`: literal text `sch/actual` in col A/T + numeric scheduled hours

These metadata rows aren't always present for every employee — handle gracefully if missing.

---

## 4. Codes dictionary (current best understanding — verify with me)

| Code | Meaning | Implied role |
|---|---|---|
| `D` | Dinner shift | role from default-role map (or cell color) |
| `L` | Lunch shift | role from default-role map |
| `D-OC` / `D(OC)` | Dinner On-Call | same role; START field = `D-OC` |
| `D-CORE BAR` | Bartender Core (dinner) | Bartender Core |
| `D-Junior BAR` | Bartender Junior (dinner) | Bartender Junior |
| `D-Freshman-B` / `D-Freshman BAR` | Bartender Freshman (dinner) | Bartender Freshman |
| `L-Freshman-B` / `L-Freshman-BAR` / `L-Freshman BAR` | Bartender Freshman (lunch) | Bartender Freshman |
| `D-EXPO` | Expo (dinner) | Expo |
| `D-STOCKER` | Stocker (PA only — bartender helper) | Stocker |
| `D-STK/BB` | Stocker / Barback (SV only) | Stocker |
| `D-float` | Floating server/SA (dinner) | role from default-role map |
| `Reciever` (typo) | Receiver — special role | Receiver |
| `Meze Kebab` | working at Meze Kebab restaurant | skip on lineup |
| `MK` | shorthand for Meze Kebab | skip on lineup |
| `Sunnyvale` (text inside PA cell) | working at SV that day; real entry is in the SV block | use SV-side data, ignore PA cell |
| `Palo Alto` (text inside SV cell) | symmetric inverse | use PA-side data |
| `XXXXXXXX` | unavailable (fixed off / leave) | skip |
| `pg 2` | private/group event | skip on lineup |
| `TBD` | start time to be determined | render literally |
| empty | nothing scheduled | skip |

If you find a code I haven't listed, **add it to the dictionary with `meaning: UNKNOWN`** and ask me at the end.

---

## 5. Color dictionary

| Hex (or shade) | Meaning | Override |
|---|---|---|
| `FFC000`, `F4B084`, `ED7D31`, `F4B183`, `F8CBAD`, `FCE4D6` (orange family) | Working at the bar | Force role = Bartender (tier from text code or default) |
| `000000`, `1A1A1A`, `262626`, `404040` (very dark) | Requested day off | Skip the row, ignore cell text |
| `FFFFFF` or `None` | Normal | No override |

If you see a fill color you can't categorize, log it and ask me.

---

## 6. Cross-location worker detection

Look at every (name, week, day) combination. If the SAME name has an active code on **both PA AND SV the same day**, that person works at both locations that day.

The schedule convention is roughly:
- One side = lunch (shorter shift)
- Other side = dinner (longer shift)

The `in` code (`L` vs. `D`) clarifies which side is which.

Examples I expect you to detect from the existing schedule:

| Name | PA shift | SV shift |
|---|---|---|
| Burak | dinner Server | lunch Server |
| Sezer | lunch Receiver | dinner Receiver |
| Diana | lunch Bartender Freshman | dinner Stocker / Barback |
| Onur | (rare) full day Junior Bartender | — |

If you find more cross-location workers, surface them.

---

## 7. Disambiguation

- `Mert` (PA, Server) and `Mert En` (SV, SA) are **different people**. Match by full string only.
- `Carlos` and `Carlos Toj` are different.
- `Merve Kozlu` / `Merve K.` are the same; `Merve Ozgon.` is different.
- `Juan Alma.` (with the period) is the canonical form.
- `Mario Alma.` is a different person (often appears in SV).

For variants like `Merve K.` ↔ `Merve Kozlu`, mark them as **aliases** of the same canonical record.

---

## 8. Output: deliverables

When done, I expect these files:

```
C:\Users\refet\OneDrive\Desktop\AI Projects\Scheduler Reader\config\
├── staff.json          ← staff catalog (section A)
├── codes.json          ← codes dictionary (section B)
├── colors.json         ← color dictionary (section C)
├── layout.json         ← schedule layout map (section D)
└── cross_location.json ← cross-location worker mapping (section E)
```

Plus a Python module `schedule_kb.py` that:
- Loads all five JSONs at import
- Exposes typed helpers:
  ```python
  from schedule_kb import staff, codes, colors, layout, cross_loc
  staff.lookup("Burak")            # → StaffRecord(name="Burak", default_role={"lunch": "Server", "dinner": "Server"}, locations=["PA", "SV"], …)
  codes.parse("D-CORE BAR")        # → CodeMeaning(shift="dinner", role="Bartender", tier="Core")
  colors.classify(fill_hex)        # → "BARTENDER" | "OFF" | "NORMAL"
  layout.day_columns("FRI", "PA")  # → ("J", "K")  (in_col, out_col)
  cross_loc.is_cross_location("Burak")  # → True
  ```
- Has a `validate()` function that scans the master schedule and reports unknown codes, colors, or names.

---

## 9. Validation flow (run this before saving)

After parsing, **do not save the configs immediately.** First:

1. Print a structured summary:
   ```
   Found 47 distinct employees:
     PA primary (32): Micah, Siyana, Burak, Busra, Sumit, Marinos, Eren, Kevin, Mahmut, ...
     SV primary (12): Firuze, Mert En, Carlos Toj, ...
     Cross-location (4): Burak (PA dinner / SV lunch), Sezer (PA lunch / SV dinner), Diana (...), Onur (...)
     UNKNOWN role (3): [Adie, Alexa, Jonatan] — please confirm.
   
   Found 14 codes:
     D, L, D-OC, D-CORE BAR, ... (all known)
     UNKNOWN: [list any not in dictionary]
   
   Found 6 distinct fill colors on 'in' cells:
     FFC000 (orange) → BARTENDER (487 cells)
     000000 (black) → OFF (1240 cells)
     FFFFFF (white) → NORMAL (920 cells)
     UNKNOWN: [any others]
   ```
2. **Wait for me to confirm or correct** before writing the JSONs.
3. After my OK, write all five JSONs and the Python module.

---

## 10. Don't write code yet — ask me first

Before scaffolding, ask me:

1. **Should I (Code Mode) maintain a `staff.json` that's editable in plain text, or build a tiny CLI that lets Refet add/edit staff interactively?** I prefer plain JSON so I can `git diff` it.
2. **What format do I want for the `default_role` field** when a person works lunch and dinner with different roles (like Diana)? Suggested:
   ```json
   "default_role": { "lunch": "Bartender Freshman", "dinner": "Stocker" }
   ```
3. **For names that appear on both PA and SV blocks the same day**, should the catalog mark `default_location: "BOTH"`, or list them as separate entries per location? (My preference: `BOTH` with side-specific role mapping.)
4. **Anything in the codes/colors dictionaries that looks wrong from your scan of the actual schedule?**
5. **How do I want unknown new employees handled at runtime** (not now, but later by the lineup tool)? Two options:
   - (a) Tool prompts at runtime, updates `staff.json`.
   - (b) Tool fails with "please add to staff.json", I edit manually, re-run.

Once I answer these, draft the file structure, show me a sample of `staff.json` for **5 employees** (one each: server, SA, bartender core, expo, cross-location), and **wait for my approval** before generating the full files.

---

## 11. Don't lose context

These earlier docs in the same folder cover the same restaurant; refer to them but don't blindly trust them — they were written iteratively:

- `Lineup Tool — Code Mode Brief.md` — narrower scope (just lineup builder)
- `Lineup Auto-Generation — Code Mode Prompt.md` — auto-build all 7 lineup tabs from schedule

This new prompt is the **foundation** — both tools above will consume the JSON outputs you produce here.

— Refet
