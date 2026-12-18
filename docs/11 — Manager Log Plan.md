# Sophra Manager Log — Plan & Architecture

*Working plan for the per-shift manager log + special-days calendar. Lives as a module inside the Sophra app, alongside Schedule / Ordering / Inventory / Finans Lab.*

---

## Decisions locked (Jun 2026)

1. **Placement** — ships *with* Sophra as a module in the existing app (`beverage-management` repo / future unified app), reusing its auth, `Organization → Membership → Location`, and sales pipeline. Not a separate subdomain for now.
2. **Cadence** — **per-shift (AM / PM handoff)**. Each shift files its own entry so the next manager inherits a clean handoff.
3. **v1 scope** — **manual log core + special-days calendar**. The calendar must support *both* pre-seeded holidays *and* manually-added company-specific dates.
4. **API-ready, API-free** — build the normalized data model and adapter seam now so Toast / OpenTable / Tripleseat drop in later with zero downstream rework. Manual entry is just the first adapter.

---

## Why Sophra is already set up for this

The `beverage-management` app provides the bones a manager log needs:

- **Multi-tenant model** — `Organization`, `Membership`, `Location` already exist (Palo Alto, Sunnyvale, Meze Kebab map to `Location`).
- **Auth + roles** — Supabase auth with the Owner/Manager vs Staff split the log depends on.
- **Sales infrastructure** — a `SalesSnapshot` model and `lib/sales` pipeline already ingest POS-style data. The log's metrics should feed the *same* normalized layer, not a parallel one.
- **Shared brand chrome + design language** — cream chrome / white canvas, pill buttons, Inter, the locked palette. The log inherits all of it.

Stack to match: Next.js (latest — read `node_modules/next/dist/docs/` first per `AGENTS.md`), Prisma + PostgreSQL (multiSchema), Supabase, shadcn/ui + Tailwind, react-hook-form + zod, sonner.

---

## How other operators do this (research synthesis)

Category leaders: 7shifts Manager Log Book, ShiftNote / ShiftForce, Fourth, Restaurant365, MOD Reports, Xenia. The physical original everyone digitized is the **Manager's Red Book**. Consistent patterns worth copying:

- **Categorized shift notes** routed to the right manager. Standard buckets: Maintenance, HR/Staffing, Guest Relations, Kitchen/Prep, Sales, Safety/Incidents, Cash.
- **Shift-to-shift handoff** — notes + follow-up tasks the incoming manager must action. (This is exactly why we chose per-shift cadence.)
- **Void/comp tracking as anti-theft** — log *which manager approved* each void/comp, flag voids *after close* (the classic cash-skim vector), and watch comp trends *per server* (repeated comps usually flag a POS-training gap, not generosity).
- **Guest incidents** — what happened, how it was resolved, what was comped.
- **End-of-day report** auto-compiled for the owner/team: sales vs. forecast, covers, weather, headcount, open follow-ups.
- **Multi-location roll-up** — owner sees every location's day in one view.

---

## Feature spec — v1

### 1. Per-shift log entry

One `LogEntry` per **location × business date × shift** (AM / PM, extensible to MID/late). Fields:

- Author (manager on duty), weather, headcount/covers, free-form summary.
- **Categorized notes** (`LogNote`): pick a category (Maintenance, HR/Staffing, Guest Relations, Kitchen/Prep, Sales, Safety/Incident, Cash, Marketing/Event), write the note. Category drives later routing/filtering.
- **Incidents** (`LogIncident`): type, severity, description, who was involved, resolution, comped amount, optional follow-up task that carries to the next shift.
- **What went well / what went wrong** — two quick prompts so it's fast to fill at close.
- **Voids & comps** — entered manually for now (totals + optional line items with server + approving manager + after-close flag). This same table is what the Toast adapter will later populate automatically.
- **Status** — draft → submitted. Submitting an AM shift surfaces its open follow-ups on the PM shift's screen (the handoff).

### 2. End-of-day / end-of-shift report

Auto-compiled summary per shift and a rolled-up daily view: covers, net sales, voids $, comps $, labor %, incidents, open follow-ups. Owner gets a multi-location roll-up. (Email/scheduled delivery can reuse the existing email settings on `Organization` — `emailProvider`, `orderEmailFrom`, etc.)

### 3. Special-days calendar

A `SpecialDay` table powering proactive heads-ups elsewhere in Sophra.

- **Pre-seeded**: US federal holidays + restaurant-critical dining days (Valentine's, Mother's Day, Father's Day, NYE, Super Bowl Sunday, etc.).
- **Manual company days**: the team can add their own — Meyhouse anniversary, jazz-club special events, private-event blocks, cultural/Turkish dates, local Palo Alto/Sunnyvale events. Each with a `leadDays` value.
- **Heads-ups**: when a special day is within its lead window, surface a banner in **Schedule** ("Mother's Day is in 9 days — staff up") and **Ordering** ("order before the long weekend"). v1 can start with an in-app banner; scheduled reminders are a fast follow.

---

## The API-ready seam (the important part)

Goal: "have the background ready" for Toast / OpenTable / Tripleseat without those APIs today.

**Normalized model + adapter pattern.** Define one internal `DayMetrics` shape (covers, net sales, voids $/count, comps $/count, labor %, `source`). Every data path writes that same shape:

```
ManualAdapter   → DayMetrics { source: MANUAL }   ← today
CsvImportAdapter→ DayMetrics { source: CSV }       ← today
ToastAdapter    → DayMetrics { source: TOAST }     ← when API granted
OpenTableAdapter→ DayMetrics { source: OPENTABLE } ← when API granted
TripleseatAdapter→DayMetrics { source: TRIPLESEAT }← when API granted
```

Nothing downstream changes when an API arrives — it's purely additive. Concretely:

- **`PosConnection`** model + a stubbed Settings page that's ready to hold encrypted provider credentials (status: disconnected today).
- **Adapter interface** (`fetchDayMetrics(location, date)`) with only the `Manual` + `Csv` implementations wired now; provider stubs return "not connected."
- **Sync seam** — a Supabase edge function / cron entry point that currently no-ops; later it calls the live adapters nightly.

**"Suggestions from last year"** then becomes a plain query against `DayMetrics`: same calendar date *and* same weekday a year prior, joined to `SpecialDay`. It works on manual data on day one and gets richer as real POS data flows in. Integration notes for later:

- **Toast** — read-only "Standard API access" covers orders, net sales, discounts, voids. Richest source for the void/comp goals.
- **OpenTable** — partner API gives covers + reservation/guest data. Note their 2026 policy requiring it be the *primary* reservation system.
- **Tripleseat** — private-event/banquet bookings. Relevant to the jazz club + PDR side of Meyhouse.

---

## Data model (Prisma sketch — `managerlog` schema)

```prisma
model LogEntry {
  id           String   @id @default(cuid())
  organizationId String
  locationId   String
  businessDate DateTime              // the operating day
  shift        String                // "AM" | "PM" | "MID"
  authorId     String                // Membership / user
  weather      String?
  covers       Int?
  summary      String?
  wentWell     String?
  wentWrong    String?
  status       String   @default("DRAFT")  // DRAFT | SUBMITTED
  notes        LogNote[]
  incidents    LogIncident[]
  createdAt    DateTime @default(now())
  updatedAt    DateTime @updatedAt
  @@unique([locationId, businessDate, shift])
  @@schema("managerlog")
}

model LogNote {
  id        String @id @default(cuid())
  logEntryId String
  category  String                  // MAINTENANCE | HR | GUEST | KITCHEN | SALES | SAFETY | CASH | EVENT
  body      String
  @@schema("managerlog")
}

model LogIncident {
  id          String @id @default(cuid())
  logEntryId  String
  type        String
  severity    String                // LOW | MED | HIGH
  description String
  involved    String?
  resolution  String?
  compedCents Int?
  followUp    String?               // carries to next shift
  resolved    Boolean @default(false)
  @@schema("managerlog")
}

model DayMetrics {                    // normalized, API-ready
  id           String @id @default(cuid())
  locationId   String
  businessDate DateTime
  shift        String?
  covers       Int?
  netSalesCents Int?
  voidsCents   Int?
  voidsCount   Int?
  compsCents   Int?
  compsCount   Int?
  laborPct     Float?
  source       String                // MANUAL | CSV | TOAST | OPENTABLE | TRIPLESEAT
  @@unique([locationId, businessDate, shift, source])
  @@schema("managerlog")
}

model VoidCompLine {                  // optional line detail / anti-theft
  id            String @id @default(cuid())
  locationId    String
  businessDate  DateTime
  kind          String               // VOID | COMP
  amountCents   Int
  serverName    String?
  approvedById  String?
  afterClose    Boolean @default(false)
  reason        String?
  source        String  @default("MANUAL")
  @@schema("managerlog")
}

model SpecialDay {
  id            String @id @default(cuid())
  organizationId String?              // null = global seeded; set = company-specific
  date          DateTime?             // explicit date
  recurrence    String?              // e.g. "annual-fixed", "nth-weekday" for Mother's Day
  name          String
  type          String               // FEDERAL | DINING | LOCAL | HOUSE
  leadDays      Int    @default(7)
  notes         String?
  @@schema("managerlog")
}

model PosConnection {                 // scaffolding for later
  id            String @id @default(cuid())
  organizationId String
  provider      String               // TOAST | OPENTABLE | TRIPLESEAT
  status        String  @default("DISCONNECTED")
  credentials   String?              // encrypted blob, null today
  lastSyncedAt  DateTime?
  @@schema("managerlog")
}
```

---

## Phasing

- **Phase 1 — Manual log core.** Per-shift entry (notes, incidents, voids/comps, well/wrong), submit + AM→PM handoff, per-shift and daily roll-up views, owner multi-location dashboard. Fully usable with zero integrations.
- **Phase 2 — Special-days calendar.** Seeded holidays + manual company days, lead-time banners wired into Schedule and Ordering.
- **Phase 3 — "This day last year."** Lookups against `DayMetrics` + `SpecialDay`; surfaced when building the schedule / ordering for an upcoming special day.
- **Phase 4 — Integration adapters.** Toast first (richest void/comp + sales), then OpenTable (covers), then Tripleseat (events) — each just a new adapter writing `DayMetrics`.

---

## Open questions for next pass

1. **Module name** — "Logbook", "Daybook", "Daily Log", or "Manager Log" in the Sophra nav?
2. **Who fills it** — only Manager-role members, or can Staff append read-receipts/notes?
3. **Report delivery** — in-app only for v1, or also a scheduled end-of-day email to the owner?
4. **Shift definition** — fixed AM/PM, or per-location configurable shift boundaries?
5. **Schema home** — new `managerlog` Postgres schema (shown above) vs. folding into the existing `beverage` schema.
