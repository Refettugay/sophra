# Auto-Generate Weekly Lineups from Schedule — Code Mode Prompt

> Paste this whole document into Claude Code. Read it end-to-end before writing any code. Ask me anything ambiguous before starting.

---

## Goal

Extend my schedule tool so that **the moment a weekly schedule is generated, the matching weekly Lineup workbook is also generated automatically** — with all 7 daily tabs (Mon–Sun) filled in correctly.

I should never have to ask anyone for a daily lineup again. The lineup file should sit next to the schedule, ready, with each day already laid out per the rules below.

---

## 1. Context

- I'm Refet Tugay. I run **Meyhouse Restaurant & Jazz Club** — two locations: **Palo Alto (PA)** and **Sunnyvale (SV)**.
- A third operation **Meze Kebab** appears in the master schedule but is **NOT** in lineups. Skip it.
- I'm building this in Code Mode myself. The schedule generator is already (or will be) ours; this prompt is about adding the **auto-lineup** step.
- My assistants will operate this. They are not technical. The flow must work with one click / one command.

## 2. File system layout (Windows / OneDrive)

```
C:\Users\refet\OneDrive\Desktop\AI Projects\
└── Scheduler Reader\
    ├── Schedule (for AI).xlsx                     ← master schedule (input)
    └── Lineups\
        └── Lineup YYYY.MM.DD - YYYY.MM.DD.xlsx    ← weekly lineup (output)
```

- **One Lineup workbook per week.** Each weekday is a **tab** inside it (`Mon MM-DD`, `Tue MM-DD`, …, `Sun MM-DD`) ordered chronologically Mon→Sun.
- **Filename:** `Lineup YYYY.MM.DD - YYYY.MM.DD.xlsx` (the week's Mon–Sun date range, `.` separators). Example: `Lineup 2026.04.27 - 2026.05.03.xlsx`.
- The "Lineup " prefix groups files together; the date suffix sorts them chronologically (newest at bottom in File Explorer A→Z view).

## 3. Master schedule structure (input)

File: `Schedule (for AI).xlsx`

- Workbook has multiple **week tabs**, named like `04.27 - 05.03` (MM.DD - MM.DD format).
- Each week tab has **3 location blocks side-by-side**:
  - **PA**: columns A–R
  - **SV**: columns T–AK
  - **Meze Kebab**: columns AM–BC (skip — not on lineup)
- Within each location block:
  - Row 4: dates per day
  - Row 5: day names (`MON`, `TUE`, `WED`, `THUR`, `FRI`, `SAT`, `SUN`)
  - Row 6: `in` / `out` headers
  - Row 7+: one employee per row, sometimes followed by 1–2 metadata rows (`time`, `sch/actual`)
- Per day, per employee, two columns: `in` (code/code+role) and `out` (usually empty in our use).

### Day-of-week column map (per location block)

| Day | PA `in` col | PA `out` col | SV `in` col | SV `out` col |
|---|---|---|---|---|
| MON | B | C | U | V |
| TUE | D | E | W | X |
| WED | F | G | Y | Z |
| THUR | H | I | AA | AB |
| FRI | J | K | AC | AD |
| SAT | L | M | AE | AF |
| SUN | N | O | AG | AH |

(Use `openpyxl.utils.get_column_letter` and `column_index_from_string` to keep this clean.)

### Schedule codes (in the `in` cell)

| Code | Meaning | Lineup role |
|---|---|---|
| `D` | Dinner | role inferred from name's default (see below) |
| `L` | Lunch | role inferred from name's default |
| `D-OC` / `D(OC)` | Dinner On-Call | same role; START written as `D-OC` |
| `D-CORE BAR` | Bartender Core (dinner) | Bartender Core |
| `D-Junior BAR` | Bartender Junior (dinner) | Bartender Junior |
| `D-Freshman-B` / `D-Freshman BAR` | Bartender Freshman (dinner) | Bartender Freshman |
| `L-Freshman-B` / `L-Freshman-BAR` / `L-Freshman BAR` | Bartender Freshman (lunch) | Bartender Freshman |
| `D-EXPO` | Expo (dinner) | Expo |
| `D-STOCKER` | Stocker (dinner) | Stocker |
| `D-STK/BB` | Stocker / Barback (SV-only dinner) | Stocker |
| `D-float` | Floating SA / Server (dinner) | role inferred from default |
| `Reciever` (note typo) | Receiver — special role | Receiver |
| `Meze Kebab` / `MK` | working at Meze Kebab | **skip** (not on lineup) |
| `Sunnyvale` text inside cell | scheduled for Sunnyvale (cross-loc) | the cell on SV side has the real shift |
| `XXXXXXXX` | unavailable / fixed off | **skip** |
| `pg 2` | private/group event 2 | **skip on lineup** (special event flag) |

### Cell-color signals

- **Orange-shaded cell** (`FFC000`, `F4B084`, `ED7D31`, `F4B183`, similar) on the `in` cell = **working at the bar** (Bartender), regardless of code text.
- **Black-shaded cell** (`000000`, `1A1A1A`, dark grays) = **requested day off**. **Ignore the cell's text contents entirely** — treat as off. (I sometimes leave the usual shift label there as a personal memory aid.)
- White or no fill = normal interpretation by code.

### `time` row

The row immediately below an employee row (when the next row's col A says `time`) holds the **active working start time** — the time AFTER their 30-minute break. Examples: `16:30`, `16:45`, `17:30`, `11:30`, `10:30`.

> **CRITICAL: this is NOT the clock-in time.** See section 5.

If the `time` row is missing or blank but the `in` code is set (e.g., `D-OC`, `TBD`), use the code as-is for the START field.

## 4. Lineup output format

Mirror the existing `Lineup 2026.04.27 - 2026.05.03 FIXED.xlsx` exactly. Every tab in that file is a known-good template (Tue, Wed, Thu).

### Tab naming and order
- Tab name: `{DayAbbr} MM-DD` (e.g., `Mon 04-27`, `Tue 04-28`, …, `Sun 05-03`).
- Tab order: chronological Mon → Sun.

### Per-tab sheet layout (relative rows; absolute positions vary with content size)

```
R1     [merged B1:O1]   DAILY LINE-UP   |   {DayName}, {Month} {Day}, {Year}
R2     [merged B2:E2 / G2:J2 / L2:O2]  PALO ALTO  |  SUNNYVALE  |  (Meze blank)
R3     [merged B3:E3 / G3:J3 / L3:O3]  LUNCH      |  LUNCH      |  LUNCH
R4     B-E: NAME / START / POSITION / STATION   G-J: same   L-O: same
R5+    Lunch entries (PA in B-E, SV in G-J)
       <blank row>
R(n)   [merged] DINNER section header
R(n+1) NAME / START / POSITION / STATION row again
R(n+2+) Dinner entries
       <blank rows>
       LEGEND section (color reference)
       <blank rows>
       NOTES & OPEN QUESTIONS  ← header only; body LEFT BLANK
```

### Column convention

- **PA:** B (NAME), C (START), D (POSITION), E (STATION)
- **SV:** G (NAME), H (START), I (POSITION), J (STATION)
- STATION is always blank in generated output — I fill it manually if I want.

### Position ordering within each location/shift

Strictly:
1. Hostess
2. Servers
3. Server Assistants (SA / Busser)
4. Bartenders — Core, then Junior, then Freshman (tier order)
5. Expo
6. Stocker
7. Receiver (if any)

### Per-role row colors (fill of all 4 cells in the row)

Don't flatten to one color. Each role has its own.

| Role | Hex |
|---|---|
| Hostess | `#F4CCCC` light pink |
| Server | `#CFE2F3` light blue |
| SA / Busser | `#FFF2CC` light yellow |
| Bartender Core | `#FFD966` gold |
| Bartender Junior | `#FFE599` lighter gold |
| Bartender Freshman | `#FFEFC1` very light gold |
| Expo | `#D9EAD3` light green |
| Stocker | `#D9D9D9` light gray |
| Receiver | `#D9D9D9` (same as Stocker) |

## 5. Time conversion — clock-in vs. schedule (CRITICAL)

The schedule shows **active working start** (post-break). The lineup shows **clock-in time**.

| Schedule shows | Lineup writes |
|---|---|
| `4:30 PM` (Hostess dinner) | `4:00 PM` |
| `4:45 PM` (most dinner staff) | `4:15 PM` |
| `5:30 PM` (later dinner) | `5:00 PM` |
| `11:30 AM` (lunch) | `11:30 AM` (no change) |
| `10:30 AM` (lunch) | `10:30 AM` (no change) |
| `D-OC` / `D(OC)` | `D-OC` (no change) |
| `TBD` | `TBD` (no change) |
| empty/None | leave START blank |

**Rule:** Dinner shifts (≥5 hours, staff get 30-min break) → lineup time = schedule time **− 30 minutes**. Lunch shifts → no change.

Apply to both `datetime.time` objects and string forms (`"4:45 PM"`).

## 6. Empty slot rules

After the last filled entry of each role, leave **empty rows** for walk-in/extra staff:

- **Dinner (per location):** 2 empty Server, 2 empty SA, 1 empty Bartender.
- **Lunch (per location):** 1 empty per role that has at least one filled entry.

**Empty row = ALL cells blank** (name, start, AND position). Only the row's **fill color** indicates the role. Do NOT pre-fill the position text.

Empty Bartender slot → use Junior color (`#FFE599`).

## 7. Cross-location and special-case workers

Some staff work one location for lunch and another for dinner. The schedule shows them in BOTH location blocks for the same day. List them in BOTH lineup sections (lunch-side and dinner-side).

Examples observed in past weeks:
- **Burak:** SV lunch (Server) + PA dinner (Server)
- **Sezer:** PA lunch (Receiver) + SV dinner (Receiver)
- **Diana:** PA lunch (Bartender Freshman) + SV dinner (Stocker / Barback)
- **Onur:** rare full-day case — sometimes PA all day (11:30 AM–10:30 PM Junior Bartender). List once under **Dinner** with the actual start `11:30 AM`.

Tool should: scan both PA and SV blocks per day, build separate lineup entries on each side based on what the schedule says.

## 8. Disambiguation rules

- **`Mert` (PA, Server)** and **`Mert En` (SV, SA)** are **different people**. Match by exact name string.
- **`Carlos`** vs **`Carlos Toj`** — different.
- **`Merve Kozlu`** vs **`Merve Ozgon.`** vs **`Merve K.`** — different people; do not collapse.
- **PA has NO Stocker** as its own role. Bartender does the bar stocking.
- **SV `Stocker` = junior bartender** (stocks restaurant + helps bartender). Listed under Bartender section in lineup but with role label `Stocker` or `Stocker/Barback` and gray color.
- A person's role can change day-to-day. **Don't fix a person to a single role** — read the role from each day's code/cell color.

## 9. Default-role fallback (when schedule shows just `D` or `L`)

If schedule cell says only `D` or `L` (no `-EXPO`, `-BAR`, etc.), determine role this way:

1. **Cell-color hint:** orange fill → Bartender (tier ambiguous → ask user OR default to Junior).
2. **Maintain a per-name default-role map.** Build/learn from past lineups + my confirmation. Examples:
   - `Micah` / `Siyana` / `Firuze` / `Adie` → Hostess
   - `Burak`, `Marinos`, `Eren`, `Kevin`, `Sumit`, `Mahmut`, `Mert`, `Alejandro`, `Leyla`, `Yusuf Ceylan`, `Rehant`, `Carlos`, `Busra`, `Nelly`, `Randy` → Server
   - `Juan Alma.`, `Leonardo`, `Dang`, `Noel`, `Mert En`, `Carlos Toj`, `Zeki`, `Mehmet`, `Batuhan`, `Mario Alma.` → SA
   - `Noiela`, `Merve Kozlu`, `Sezer`, `Can`, `Onur`, `Yasin Berkoglu`, `Ferhat`, `Meryem`, `Diana`, `Merve Ozgon.` → Bartender (tier varies)
   - `Hakan` → Stocker (PA) — bartender helper
   - `Ersin`, `Memo` → Expo
3. **Unknown name:** prompt user once: "I don't know `<Name>`'s role — please pick: Hostess / Server / SA / Bartender (Core/Junior/Freshman) / Expo / Stocker / Receiver". Save the answer in a JSON config file (e.g., `staff_roles.json`) so it's remembered next time.

## 10. Day-off handling

Cells with **black/dark fill** (or `XXXXXXXX` text) → off. **Ignore contents.** I sometimes leave their usual shift label inside the blacked-out cell as a personal note. Don't put them on the lineup.

## 11. Notes section

Each tab ends with a `NOTES & OPEN QUESTIONS` section. **Always leave the body empty.** I write my own notes there per day. Don't auto-generate boilerplate.

## 12. Tech requirements

- **Language:** Python 3.10+
- **Library:** `openpyxl`
- **Distribution:** my assistants run this. Either:
  - A `.bat` file in the OneDrive folder that runs the Python script, OR
  - A standalone `.exe` built with PyInstaller.
- **UX:** When schedule generation finishes, show:
  ```
  ✅ Schedule saved.
  ✅ Lineup workbook generated: Lineup 2026.04.27 - 2026.05.03.xlsx
     - Mon 04-27: 12 PA / 11 SV
     - Tue 04-28: 14 PA / 13 SV
     ...
     - Sun 05-03: 10 PA / 9 SV
  Open it now? [Y/n]
  ```
- **No interactive prompts mid-generation** unless an unknown name appears (then ask once and save).
- **Auto-detect the latest schedule week tab** if no week is specified, OR let the user choose.

## 13. openpyxl quirks (saved hours of debugging)

These bit me badly building the manual version. Don't repeat:

- `Cell._style` is a tuple of indices into the workbook's style tables. **Copying `_style` between WORKBOOKS produces broken indices** and Excel shows "Repaired Records" warning on every open. → **Always copy actual style objects** (`copy(cell.font)`, `copy(cell.fill)`, `copy(cell.border)`, `copy(cell.alignment)`, `cell.number_format`, `copy(cell.protection)`).
- `worksheet.insert_rows(idx, n)` does **not** shift merged cell ranges below `idx`. → Manually unmerge ranges with `min_row >= idx` BEFORE insertion, then re-merge them at `min_row + n` AFTER.
- Capture template-row styles into snapshots **before** writing any data rows — otherwise downstream writes overwrite a row that's supposed to be a template.
- `MergedCell` (sub-cells of a merged range) are read-only; check before assigning value.
- For empty cells, set `cell.fill = PatternFill(fill_type=None)` to clear leftover color.
- Always `os.chmod(out_path, 0o600)` before saving — uploaded/copied files often inherit read-only perms.

## 14. OneDrive quirks

- Files in OneDrive can be in "Files On-Demand" mode → small stub locally. Tool should warn if it can't read a file and suggest right-click → "Always keep on this device".
- After save, briefly print the absolute path so the user can manually open if auto-open fails.

## 15. What "done" looks like

You're done when:

1. Running the tool against the master schedule produces `Lineup 2026.04.27 - 2026.05.03.xlsx` with **7 tabs** (Mon–Sun), all formatted correctly — colors right, times converted, empty slots present, notes blank, no Excel "repaired records" warning on open.
2. Running it again with no schedule changes is idempotent (no breakage, no duplicates).
3. Running it after I edit the schedule (e.g., swap an employee for one day) updates only the affected tab, preserving any manual notes I've added in unaffected tabs.
4. An unknown employee triggers a one-time prompt and is remembered next time.
5. My assistant can run it without me on Slack.

## 16. Test cases

Build the tool, then validate with these 3 actual weeks I have data for:

- **Week 04.27 – 05.03**: master file `Schedule (for AI).xlsx`, sheet `04.27 - 05.03`. Should produce 7 tabs.
- Visually compare your `Tue 04-28`, `Wed 04-29`, `Thu 04-30` against the existing `Lineup 2026.04.27 - 2026.05.03 FIXED.xlsx` — they should match (mod the manual notes I had typed in earlier).
- For Friday, Saturday, Sunday: spot-check by hand against the master schedule.

## 17. Edge cases

- **Onur-style 11-hour shifts:** list once under Dinner, START = real start (`11:30 AM`).
- **Same employee in PA + SV the same day:** list separately on each tab section.
- **New employees never seen:** prompt once for default role + tier, save to `staff_roles.json`.
- **Cell color detection:** orange fill on `in` cell = bartender override (regardless of code text).
- **Black-shaded "off" cells:** skip the row entirely.
- **`Reciever` role:** special. Place at bottom of section, gray color.
- **Lunch shifts <5 hours:** no break, no time conversion.
- **`time` row missing:** fall back to position-default start times (Hostess dinner = 4:30 PM → 4:00 PM, dinner default = 4:45 PM → 4:15 PM, lunch default = 11:30 AM).
- **`Sunnyvale` / `Palo Alto` / `MK` text inside an in cell:** that means the person works at the OTHER location that day; their actual shift will appear in the other block. Don't double-list.

## 18. Architecture I'd suggest (you choose)

- `schedule_reader.py`: parses the master schedule for a given week, returns a structured object: `{ "Mon": {"PA": [...], "SV": [...]}, "Tue": {...}, ... }`.
- `lineup_writer.py`: takes that structured object + a template (the FIXED workbook) and emits the weekly Lineup workbook.
- `staff_roles.py`: persistent JSON map of name → default role/tier; prompts for unknown names.
- `cli.py`: glue — runs after schedule generation, calls reader → writer → opens output.

## 19. Don't write code yet

Read this end-to-end. Then ask me:

1. Anything in section 7 (cross-location) or section 8 (disambiguation) that's unclear from a real-data sample.
2. Whether my schedule generator already produces clean week tabs you can rely on, or if you need to handle messy edge cases first.
3. Confirm filename / tab name conventions.
4. How you'd like the unknown-name prompt to flow.

Once I confirm, you can scaffold the project.

---

## Reference files

- Master schedule: `C:\Users\refet\OneDrive\Desktop\AI Projects\Scheduler Reader\Schedule (for AI).xlsx`
- Existing weekly lineup (good template — mirror its formatting): `C:\Users\refet\OneDrive\Desktop\AI Projects\Scheduler Reader\Lineups\Lineup 2026.04.27 - 2026.05.03 FIXED.xlsx`
- Earlier brief (older, narrower scope; use as supplemental context if helpful): `C:\Users\refet\OneDrive\Desktop\AI Projects\Scheduler Reader\Lineup Tool — Code Mode Brief.md`

— Refet
