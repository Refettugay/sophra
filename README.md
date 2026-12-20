# Sophra

Restaurant operations for Meyhouse: scheduling, tip calculation, kiosks on iPads, inventory and ordering, bar recipes. This repo pins four app repos (git submodules) to known-good versions and owns the shared database.

| App | Repo | Live at | Purpose |
|---|---|---|---|
| Launcher | [runsophra-launcher](https://github.com/Refettugay/runsophra-launcher) | app.runsophra.com | Single sign-in, icon grid, team and permissions |
| Schedule | [Sophra-Schedule-Tool](https://github.com/Refettugay/Sophra-Schedule-Tool) | schedule.runsophra.com | Schedules, lineups, Tips, Team Kiosk |
| Beverage | [Sophra-Beverage-Tool](https://github.com/Refettugay/Sophra-Beverage-Tool) | beverage.runsophra.com | Inventory, ordering, costing, Beverage Kiosk, Bar Recipe Book |
| Website | [runsophra-website](https://github.com/Refettugay/runsophra-website) | runsophra.com | Marketing site (static, no backend) |

```
browser / iPad kiosk
   |  one session cookie on .runsophra.com
   v
Launcher   Schedule (+Tips, Team Kiosk)   Beverage (+Kiosk, Bar Recipes)     Website (static)
   \              |                             /
    +-------------+----------------------------+
                  v
        one Supabase project: Auth + Postgres  (schemas: public, beverage)
```

All apps: Next.js 16, React 19, TypeScript, Tailwind 4, npm, Node 24, deployed by Vercel on every push to `main`. Data flow in one line: managers and kiosks write through server actions to Postgres under row-level security; nothing streams, screens poll or refresh.

## Layout

```
apps/         launcher, schedule, beverage, website   (submodules)
database/     snapshot + seed + fingerprint + tools   (see database/README.md)
docs/         numbered design notes and prompts       (see docs/README.md)
experiments/  cookie-spike: throwaway test of the shared-cookie idea (kept for reference)
scripts/      bootstrap.ps1, check-repo.mjs
.github/      CI and the submodule-bump bot
```

## Get started

> **Access:** this repo is public (database, docs, CI). The four app repos it points to are **private**. To get the apps, your GitHub account must have read access to them and be signed in to git (`gh auth login`, or Git Credential Manager). Without access, a plain `git clone` still works and gives you everything except `apps/`.

```powershell
git clone --recurse-submodules https://github.com/Refettugay/sophra.git
cd sophra
powershell -ExecutionPolicy Bypass -File scripts/bootstrap.ps1   # installs all apps, creates .env files
```

Then:
1. Create a Supabase project and build its database: [database/README.md](database/README.md) (Demo Restoran gives you something to look at).
2. Fill the `.env` files (each app's `.env.example` documents every variable). Leave `NEXT_PUBLIC_COOKIE_DOMAIN` empty locally.
3. Run the apps: Launcher `:3001`, Schedule `:3000`, Beverage `:3002` (`npm run dev` in each `apps/<name>`).
4. Sign up on the Launcher. The first account becomes owner.

No app access (or cloned without `--recurse-submodules`)? Use `git clone https://github.com/Refettugay/sophra.git`, then `git submodule update --init --recursive` once access is granted.

## Working across repos

- **Change an app**: work in that app's repo, open a PR there. Its CI (`verify`) must pass; `main` deploys to Vercel.
- **Pointers**: this repo records which commit of each app is current. A daily bot opens one PR when an app's `main` moved; review and merge it. Nothing merges automatically.
- **Change the database**: add a migration under `database/migrations/`, update `database/fingerprint.json` ([how](database/migrations/README.md)).
- **Pull everything**: `git pull --recurse-submodules` (submodules sit at the recorded commit, not necessarily the latest `main`).

## CI at a glance

| Where | Required check | Runs |
|---|---|---|
| each app | `verify` | `npm ci`, lint (no new problems), typecheck, tests, production build with placeholder env |
| this repo | `database`, `repo` | builds a fresh Postgres from `database/`, compares schema fingerprint to production's; link and workflow hygiene |

Lint debt is recorded in each app's `eslint-suppressions.json`; it can shrink, never grow. Actions are pinned to commit SHAs. CI never holds production secrets.

## Secrets

`.env*` files are git-ignored everywhere. Real values live in Vercel and your password manager. `SUPABASE_SERVICE_ROLE_KEY` bypasses all security rules: server-side only.

## Where to look first

| Question | Go to |
|---|---|
| How do tips get calculated? | `apps/schedule/src/lib/tip-math.ts`, `docs/Tip-System-Decisions-Log.md` |
| What does a table connect to? | `database/DEPENDENCIES.md` |
| Who may open which screen? | `apps/launcher/src/lib/permissions.ts` |
| How are CSVs imported? | `apps/beverage/src/lib/sales/`, `apps/beverage/src/lib/covers/` |
| History and decisions | `docs/README.md` |
