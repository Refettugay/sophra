# Lineup Generator Tool — Code Mode Brief

## What I want you to build

A standalone, double-clickable tool that takes my master Excel schedule and generates the daily Daily Line-Up sheet for any given day. My assistants need to use it too — without needing Cowork access, Python knowledge, or me on standby. Output goes into the same weekly workbook (one tab per day).

I've been working with another Claude assistant in Cowork to do this manually for the past two days. This brief captures everything we've established so we don't restart from zero. Read it end-to-end before writing code.

---

## 1. Who I am, what we run

- I'm Refet Tugay. I run **Meyhouse Restaurant & Jazz Club** — two locations:
  - **Palo Alto (PA)**
  - **Sunnyvale (SV)**
- A third operation **Meze Kebab** appears in the master schedule but does NOT appear in lineup sheets. Skip it.

## 2. File system layout (Windows / OneDrive)

```
C:\Users\refet\OneDrive\Desktop\AI Projects\
├── Scheduler Reader\
│   ├── Schedule (Hour Format).xlsx           ← master schedule (input)
│   └── Lineups\
│       └── Lineup YYYY.MM.DD - YYYY.MM.DD.xlsx   ← weekly output, e.g. "Lineup 2026.04.27 - 2026.05.03.xlsx"
└── SOP\                                       ← reference SOP docs (already done, don't touch)
    ├── Service SOP\
    └── Sideworks and Cleaning Duties\
```

- **One workbook per week.** Days live as **tabs** inside it (`Tue 04-28`, `Wed 04-29`, etc.) ordered chronologically Mon→Sun.
- **Filename pattern:** `Lineup YYYY.MM.DD - YYYY.MM.DD.xlsx` (the date range of that week, Mon–Sun). The "Lineup " prefix groups files together; the date suffix sorts them so newest is at the bottom in File Explorer A→Z view.
- New day request for the current week → new tab in existing weekly workbook.
- New week starting → new weekly workbook.

## 3. Master schedule structure (input)

File: `Schedule (Hour Format).xlsx`

- Workbook has multiple **week tabs**, named like `04.13 - 04.19`, `04.20 - 04.26`, `04.27 - 05.03` (MM.DD - MM.DD format, the Sun–Sat or Mon–Sun range).
- Each week tab has **3 location blocks side-by-side**:
  - **PA**: columns A–R
  - **SV**: columns T–AK
  - **Meze Kebab**: columns AM–BC (skip — not on lineup)
- Within each location block:
  - Row 4: dates per day
  - Row 5: day names (`MON`, `TUE`, `WED`, `THUR`, `FRI`, `SAT`, `SUN`)
  - Row 6: `in` / `out` headers (each day = 2 columns: clock-in column, clock-out column)
  - Row 7+: one employee per row (sometimes followed by 1-2 metadata rows like `time` and `sch/actual`)
- Per-day, per-employee: `in` cell holds a code like `D`, `L`, `D-OC`, `D-CORE BAR`, etc. (full table below).

### Schedule codes I use

| Code | Meaning |
|---|---|
| `D` | Dinner shift |
| `L` | Lunch shift |
| `D-OC` | Dinner On-Call |
| `D-CORE BAR` | Bartender Core (dinner) |
| `D-Junior BAR` | Bartender Junior (dinner) |
| `D-Freshman-B` | Bartender Freshman (dinner) |
| `L-Freshman-B` | Bartender Freshman (lunch) |
| `D-EXPO` | Expo (dinner) |
| `D-STOCKER` | Stocker (dinner) |
| `D-STK/BB` | Stocker / Barback (dinner, SV-only) |
| `Reciever` | Receiver — typo for Receiver, special role |
| `Meze Kebab` | working at the other restaurant — skip |
| `XXXXXXXX` | unavailable / fixed day off |
| (text inside black-shaded cell) | requested day off — **ignore the value, treat as off** |

### Cell color signal
**Orange-shaded cell = working at the bar (Bartender)**, regardless of what text is in it. The schedule writer (me) doesn't always remember to write `BAR` in the code, but the orange fill is the truth signal. Tool should detect orange fill and infer Bartender role.

### Time format in schedule
The `time` row beneath each employee (when present) has the **active working start** — i.e., the time the employee is on the floor, AFTER their 30-minute break.

Examples:
- `time` cell shows `16:30` → employee starts work at 4:30 PM after break.
- `time` cell shows `16:45` → employee starts work at 4:45 PM after break.

> **CRITICAL: this is NOT the clock-in time.** See section 5.

## 4. Lineup output format

For an example to mirror exactly, see the existing `Lineup 2026.04.27 - 2026.05.03.xlsx` in the Lineups folder. It has 3 tabs (Tue/Wed/Thu) already correctly formatted.

### Tab naming
- Tab name: `{DayAbbr} MM-DD` (e.g. `Tue 04-28`, `Wed 04-29`, `Thu 04-30`)

### Sheet structure (per tab)
```
R1     [merged B1:O1]   DAILY LINE-UP   |   {Day name}, {Month name} {Date}, {Year}
R2     [merged B2:E2]   PALO ALTO          [merged G2:J2] SUNNYVALE      [merged L2:O2] (Meze Kebab — leave blank)
R3     [merged B3:E3]   LUNCH              [merged G3:J3] LUNCH          [merged L3:O3] LUNCH
R4     B-E: NAME / START / POSITION / STATION    G-J: same   L-O: same
R5+    Lunch entries (PA in B-E, SV in G-J)
R(n)   <blank row>
R(n+1) [merged B-E,G-J,L-O] DINNER         (location-wide section header)
R(n+2) NAME / START / POSITION / STATION row again
R(n+3+) Dinner entries
R(...) <blank rows>
R(...) [merged] LEGEND   (color-reference section)
R(...) <blank rows>
R(...) NOTES & OPEN QUESTIONS  (header only — body LEFT BLANK for me to fill manually)
```

### Per-location columns
- **PA:** B (NAME), C (START), D (POSITION), E (STATION)
- **SV:** G (NAME), H (START), I (POSITION), J (STATION)
- **Station** column is for floor station (e.g. table numbers); usually empty unless I fill it.

### Position ordering within each location/shift
Order strictly:
1. Hostess
2. Servers
3. Server Assistants (SA / Busser)
4. Bartenders — Core, then Junior, then Freshman (tiers)
5. Expo
6. Stocker
7. Receiver (if any)

### Per-role color (`fill` of all 4 cells per row)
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

## 5. Time conversion — clock-in vs schedule

The master schedule shows the time staff are **actively working** (after their break). The lineup must show the **actual clock-in time**.

| Schedule says | Lineup writes |
|---|---|
| `4:30 PM` (Hostess dinner) | `4:00 PM` |
| `4:45 PM` (most dinner staff) | `4:15 PM` |
| `5:30 PM` (later dinner) | `5:00 PM` |
| `11:30 AM` (lunch) | `11:30 AM` (no change) |
| `10:30 AM` (lunch) | `10:30 AM` (no change) |
| `D-OC` | `D-OC` (no change) |
| `TBD` | `TBD` (no change) |

**Rule:** Dinner shifts (≥5 hours; staff get a 30-min break) → lineup time = schedule time **− 30 minutes**. Lunch shifts → no change.

## 6. Empty slot rules

After the last filled entry of each role, leave **empty rows** so a manager can write in walk-in / extra staff:

- **Dinner (per location):** 2 empty Server, 2 empty SA, 1 empty Bartender.
- **Lunch (per location):** 1 empty per role that has at least one filled entry.

**Empty row = ALL cells blank** (name, start, AND position). The row's **color** indicates the role. Don't pre-fill the position text — I asked Claude to stop doing that.

> Verbatim from me: *"Bu tip extra space birkatiginda, Posisyon kutusuna bir sey yazmana gerek yok. Gerekirse ben doldururum."* (When you add this kind of extra space, you don't need to write anything in the Position box. I'll fill it if needed.)

Empty Bartender slot → use Junior color (`#FFE599`).

## 7. Special people / cross-location

Some staff work at one location for lunch and another for dinner. The schedule shows them on BOTH location blocks the same day. Examples from past lineups:

- **Burak**: SV lunch (Server) → PA dinner (Server)
- **Sezer**: PA lunch (Receiver) → SV dinner (Receiver) — receives deliveries
- **Diana**: PA lunch (Bartender Freshman) → SV dinner (Stocker / Barback)
- **Onur**: rare exception — sometimes PA all day (11:30 AM–10:30 PM Junior Bartender). List under Dinner with the actual start time `11:30 AM`.

## 8. Disambiguation gotchas

- **`Mert` (PA, Server)** and **`Mert En` (SV, SA)** are **different people**. Match by exact name.
- **`Carlos`** and **`Carlos Toj`** may be different.
- A person's role can change day-to-day. E.g., **Ferhat** is sometimes Bartender Freshman (lunch) and sometimes SA/Busser (dinner). Don't assume a fixed role per person.
- **PA has NO Stocker role.** Bartender does the bar stocking.
- **SV Stocker = junior bartender** (stocks the restaurant + helps the bartender). On the lineup, listed under Bartender section (Junior color) but with position label `Stocker` or `Stocker/Barback`.

## 9. Day-off handling

Cells with **black/dark fill** (or `XXXXXXXX` text) → the employee requested that day off. Even if the cell has text inside it (because I sometimes leave their usual shift label there as a memory aid), **ignore the contents** when the cell is blacked-out. They are off.

## 10. Notes section

Each tab ends with a `NOTES & OPEN QUESTIONS` section. **Always leave this empty.** I write notes manually for each day.

> Verbatim from me: *"Note part leave empty so i can fill it up myself."*

Don't auto-write notes like "Within each role group OC employees are listed at the bottom" — those are real operational notes I write, not boilerplate.

## 11. Tech requirements

- **Language:** Python 3.10+
- **Library:** `openpyxl` (we've already learned its quirks — see section 13)
- **Distribution:** ideally a single `.exe` built with PyInstaller, OR a `.py` + `run.bat` that my assistants double-click. They are not technical. They cannot pip install or troubleshoot Python.
- **UX flow:**
  1. Double-click the tool
  2. CLI prompts: "Which day? [Mon/Tue/.../Sun] " → user types `Fri` or a date
  3. Tool reads the master schedule for that date
  4. Tool builds/updates the right weekly lineup workbook + tab
  5. CLI shows: ✅ Done → opens the file in Excel automatically OR prints the path
- **Optional second prompt:** "Confirm any role you weren't sure about" — for cases like ambiguous bartender tier, employees not seen before, etc. Default to safe assumption (e.g., Bartender Junior for unrecognized BAR codes), but ask if confidence is low.

## 12. Edge cases the tool must handle

- **Onur-style 11-hour shifts** (covers both lunch + dinner at one location) — list once under Dinner with actual start time.
- **Same employee in PA + SV same day** — list separately on each tab section.
- **New employees** (not seen in previous lineups) — prompt for their default role + tier.
- **Cell color detection** — orange fill = bartender override (regardless of code text).
- **Black-shaded "off" cells** — skip the row entirely.
- **`Reciever` (receiver) role** — special. Place at bottom of section, gray color.
- **Lunch shifts that are <5 hours** — no break, no time conversion.
- **`time` row sometimes missing** for an employee — fall back to default start times by position (Hostess 4:30 PM → 4:00 PM, dinner default 4:45 PM → 4:15 PM, etc.).

## 13. openpyxl quirks I learned the hard way

- `Cell._style` is a tuple of **indices into the workbook's style tables** (font, fill, border). Copying `_style` between WORKBOOKS produces broken indices and Excel shows a "Repaired Records" warning. → **Always copy actual style objects** (`copy(cell.font)`, `copy(cell.fill)`, etc.).
- `worksheet.insert_rows(idx, n)` does **not** shift merged cell ranges below `idx`. → Manually unmerge ranges with `min_row >= idx` before insertion, then re-merge them at `min_row + n` after.
- Capture template-row styles into snapshots **before** writing any data rows. Otherwise downstream writes can overwrite a row that was supposed to be a template (e.g., row 18 = SA template; if you write empty Server slot to row 18 first, you destroy the SA template before later rows can use it).
- `MergedCell` (sub-cells of a merged range) are read-only; check before assigning value.
- For empty cells, set `cell.fill = PatternFill(fill_type=None)` to clear leftover color.

## 14. OneDrive quirks

- Files in OneDrive can be in "Files On-Demand" mode. The local file is then a small stub the sandbox can't read.
- Right-click → **"Always keep on this device"** forces local download.
- Even after that, sometimes the local bytes look wrong from the sandbox. Practical fallback: ask the user to re-save the file in Excel (which writes a clean local copy) or to upload it manually to the chat.
- The tool runs ON the user's computer (not in a sandbox), so it shouldn't hit this issue — but if you ever need to test against my files, expect this.

## 15. What's already done (don't redo)

These are finished and working. Don't touch them, but they're useful as reference for design language:

- **Sideworks & Cleaning Duties SOPs** (8 docs) in `SOP\Sideworks and Cleaning Duties\` — Cake Cutting Protocol design (cream `#FBF4E4` / gold `#C9A961` / black, Arial). Per-position icons (🍷 Server, 🍽 Server Assistant, 🍸 Bartender, 📖 Host).
- **Service SOPs**: `Meyhouse_Cake_Cutting_SOP_1.pdf`, `Allergies SOP.docx` in `SOP\Service SOP\`.
- **Sample lineup workbook**: `Lineup 2026.04.27 - 2026.05.03.xlsx` (Tue/Wed/Thu tabs already correctly formatted with all rules above applied). **Mirror this format exactly.**

## 16. What I'd like you to deliver

1. **A Python script** `lineup_tool.py` that runs the flow described in section 11.
2. **A `run.bat`** (or `.exe` built with PyInstaller, your call) that my assistants can double-click.
3. **A short README** for assistants — maybe 1 page, in plain language, covering: how to use it, what to do if something fails, who to ask for help.
4. **Test cases** — generate Friday 2026-05-01, Saturday 2026-05-02, Sunday 2026-05-03 lineups against my current master schedule. Add their tabs to the existing weekly workbook. Show me the output, I'll verify before you call it done.

## 17. Decisions I haven't made yet — ask me

- Which icons / fonts in the readme for assistants
- Whether the tool should overwrite an existing tab silently or ask first
- Whether to flag unusual situations (e.g. someone scheduled at a location for the first time) for me to confirm
- Any other ambiguity — **ask before assuming.** Past assistant burned hours rebuilding things due to misunderstandings.

---

**Questions to ask me before writing code:**
1. What's a typical schedule cell that confuses the existing rules? (I'll show you a real one.)
2. Do you want to extend this to also generate the schedule itself from a smaller raw data file later? (Out of scope for v1, but design accordingly.)
3. Anything in the existing lineup tabs (Tue 04-28 / Wed 04-29 / Thu 04-30) that you'd want done differently? (They're not perfect — they were built incrementally.)

When you're ready to start, confirm you've read the whole brief and ask me anything you need clarified. **Don't write code until I confirm the plan.**
