# Pending app changes (not yet applied)

The existing app repos were deliberately left untouched. Everything prepared for them is stored here as patches, one folder per app, each made against that app's `main` as of 2026-12-18 (the submodule pointers in this repo).

Each patch set adds: `.github/workflows/ci.yml` (required check `verify`), `.github/dependabot.yml` (keeps pinned actions current), `.nvmrc` (Node 24), a `typecheck` script, a rewritten README, `.env.example` (documenting every variable), and for Launcher/Schedule/Beverage an ESLint baseline (`eslint-suppressions.json`) so lint fails only on new problems. Launcher also gets an `eslint.config.mjs` (it had none). No application code changes.

## Apply (from the app's own clone, on a new branch)

```powershell
cd apps/<app>
git switch -c chore/ci-and-docs
git am ../../transition/<app>/*.patch
npm ci; npm run lint; npm run typecheck; npm run build   # expect all green
git push -u origin chore/ci-and-docs                      # then open a PR; CI runs
```

Apply order does not matter between apps. If `main` moved, `git am --3way` usually resolves it; the changed files are config and docs only.

## After the app PRs merge

1. In each app repo: Settings > Branches > require status check `verify` on `main`.
2. In this repo: `git submodule update --remote`, commit the new pointers.
3. Create a fine-grained token (read on the four app repos; contents + pull requests write on this repo) and save it as secret `SUBMODULE_TOKEN` here. This enables the `submodules` check and the daily pointer-bump PR.
4. Delete this `transition/` folder.
