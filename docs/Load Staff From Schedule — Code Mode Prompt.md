# Load Staff From Schedule — Code Mode Prompt

> One-shot task: read my schedule Excel and populate the tool's staff list. I've already taught the tool how to generate lineups; what's missing is the staff catalog. Don't make me type 50 names by hand.

---

## What I want

Read the master schedule, extract every employee, figure out each person's default role from the cell codes and colors, and save the staff list into the tool's data store.

**Source file:** `C:\Users\refet\OneDrive\Desktop\AI Projects\Scheduler Reader\Schedule (for AI).xlsx`

---

## How to read the file

### Workbook structure
- Multiple week tabs, named like `04.13 - 04.19`, `04.20 - 04.26`, `04.27 - 05.03`, etc. Skip the `TEST2` tab.
- For the most accurate role detection, **scan all week tabs**, not just the latest one. People's true role shows up across multiple weeks.

### Each week tab has 3 location blocks side-by-side
| Block | Name col | Range | Use? |
|---|---|---|---|
| Palo Alto | A | A–R | YES |
| Sunnyvale | T | T–AK | YES |
| Meze Kebab | AM | AM–BC | NO — skip |

### Where employees live
- Employee names start at row 7 in column A (PA) and column T (SV).
- Each employee occupies the row, with optional metadata rows below: `time` (their actual start time post-break) and `sch/actual` (scheduled hours).
- Skip rows where the name is `time`, `sch/actual`, `date`, blank, or starts with `#REF!`.

### Day-of-week column map (`in` cell per day)
| Day | PA `in` col | SV `in` col |
|---|---|---|
| MON | B | U |
| TUE | D | W |
| WED | F | Y |
| THUR | H | AA |
| FRI | J | AC |
| SAT | L | AE |
| SUN | N | AG |

The cell that matters is the `in` cell. Read both its **text value** and its **fill color** — both carry meaning.

---

## How to figure out each person's role

For every distinct name, look at all their `in` cells across all weeks and figure out the dominant role using these rules **in order**:

### Rule 1: Explicit role codes win
| Code in `in` cell | Role |
|---|---|
| `D-CORE BAR` | Bartender Core |
| `D-Junior BAR` | Bartender Junior |
| `D-Freshman-B` / `D-Freshman BAR` / `L-Freshman-B` / `L-Freshman-BAR` / `L-Freshman BAR` | Bartender Freshman |
| `D-EXPO` | Expo |
| `D-STOCKER` | Stocker (PA) |
| `D-STK/BB` | Stocker / Barback (SV) |
| `Reciever` (note typo) | Receiver |

### Rule 2: Cell color overrides
- **Orange fill** (`FFC000`, `F4B084`, `ED7D31`, `F4B183`, `F8CBAD`, `FCE4D6`) on an `in` cell → that person is a Bartender that day. Tier comes from text code (`CORE`, `Junior`, `Freshman`); if no tier text, default to Junior.
- **Black/very-dark fill** (`000000`, `1A1A1A`, `262626`, `404040`) on an `in` cell → requested day off. **Ignore the cell's text completely** for role detection — it's just my personal memory aid.

### Rule 3: Generic codes (`D`, `L`, `D-OC`, `D(OC)`, `D-float`)
These don't name a role. To determine the person's role, look at **other weeks/days** where they have an explicit role code or color. Pick the most-frequent role across the dataset.

### Rule 4: Skip codes (don't include in role inference)
- `Meze Kebab` / `MK` — working at the other restaurant
- `Sunnyvale` / `Palo Alto` (when written as text inside the OTHER block's cell) — cross-location pointer
- `XXXXXXXX` — fixed leave / unavailable
- `pg 2` — special event flag

### Rule 5: If still ambiguous
If a name only ever shows up with `D` or `L` (no role hints), mark `role: "UNKNOWN"`. **Don't guess.** Show me the list of unknowns at the end and let me confirm.

---

## Cross-location workers (who works both PA and SV)

A person who has active codes in **both PA and SV blocks on the same day** works at both locations that day. Detect this and tag them.

Typical pattern:
- Lunch shift (`L` code) at one location
- Dinner shift (`D` code) at the other location

Examples I expect you'll find:

| Name | Likely pattern |
|---|---|
| Burak | SV lunch (Server) → PA dinner (Server) |
| Sezer | PA lunch (Receiver) → SV dinner (Receiver) |
| Diana | PA lunch (Bartender Freshman) → SV dinner (Stocker / Barback) |
| Onur | PA full day (Junior Bartender, 11:30 AM start) — rare |

If you find more, tag them too.

---

## Same name, different person — disambiguation

Match names as **exact strings** (preserve trailing dots, casing).

These are different people:
- `Mert` (PA, Server) vs `Mert En` (SV, SA)
- `Carlos` (Server) vs `Carlos Toj` (SA)
- `Merve Kozlu` / `Merve K.` (Bartender, same person — alias) vs `Merve Ozgon.` (different person, Bartender Freshman SV)
- `Juan Alma.` (period at end is canonical) vs anything else
- `Mario Alma.` is a different person from Juan Alma.

If you see what looks like two spellings of the same name (`Merve K.` and `Merve Kozlu`), confirm with me before merging — but propose the merge.

---

## Output

Save the staff catalog into whatever data store the tool uses (JSON config, SQLite, your call — keep it editable so I can fix mistakes later).

For each employee, capture:

```json
{
  "name": "Burak",
  "default_role": {
    "lunch": "Server",
    "dinner": "Server"
  },
  "default_location": "BOTH",
  "bartender_tier": null,
  "aliases": [],
  "cross_location": true,
  "notes": "Works SV lunch + PA dinner most days",
  "status": "active"
}
```

For bartenders, fill `bartender_tier` (`Core` / `Junior` / `Freshman`) and put the role under whichever shift(s) they work.

For someone like Diana whose role differs by shift:
```json
{
  "name": "Diana",
  "default_role": {
    "lunch": "Bartender Freshman",
    "dinner": "Stocker"
  },
  "default_location": "BOTH",
  "bartender_tier": "Freshman",
  "cross_location": true
}
```

---

## Validation — show me first, save second

Before writing any data:

1. Print a structured summary of what you found:
   ```
   Found 47 distinct employees across 4 week tabs.
   
   Hostess (4): Micah, Siyana, Firuze, Adie
   Server (15): Burak, Busra, Sumit, Marinos, Eren, Kevin, Mahmut, Mert, Alejandro, Leyla, Yusuf Ceylan, Rehant, Carlos, Nelly, Randy
   SA (10): Juan Alma., Leonardo, Dang, Noel, Mert En, Carlos Toj, Zeki, Mehmet, Batuhan, Mario Alma.
   Bartender Core (1): Noiela
   Bartender Junior (4): Merve Kozlu, Sezer, Can, Onur
   Bartender Freshman (5): Yasin Berkoglu, Ferhat, Meryem, Diana, Merve Ozgon.
   Expo (2): Ersin, Memo
   Stocker (1): Hakan
   Receiver (1): Sezer (also Bartender Junior on other days)
   
   Cross-location (4): Burak, Sezer, Diana, Onur
   
   UNKNOWN role (3): [Adie, Alexa, Jonatan] — please confirm.
   
   Possible alias (verify): "Merve K." may be alias of "Merve Kozlu". Confirm?
   ```

2. **Wait for me to approve / correct** before saving anything.

3. After my OK: save the JSON / DB / whatever, and confirm where it landed.

---

## Don't write code yet

Read this, then ask me anything that's unclear from a real-data sample. Then run the parse, show me the summary, and wait. **Save only after I approve.**

— Refet
