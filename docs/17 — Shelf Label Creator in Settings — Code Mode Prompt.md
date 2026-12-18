# Shelf Label Creator in Settings — Code Mode Prompt

Copy everything in the box below into Code Mode, running in `C:\Sophra\beverage-management`.

---

You are in the repo `C:\Sophra\beverage-management` (Next.js 16 + Prisma; deploys from GitHub `Refettugay/Meyhouse-Wine-Tools`, branch `main`, which auto-deploys to the live Vercel site).

## Goal
Add a "Shelf Labels" manager to Settings → Lookup Values, matching the existing Bottle Sizes / Case Sizes / Product Categories sections on that page. Users should be able to add and remove shelf labels as chips.

This is UI-only. The backend already exists:
- `Organization.settingsShelfLabels` column (JSON string array) is already in the schema/DB.
- `getOrgSettings()` in `src/lib/actions/settings.ts` already returns `shelfLabels: string[]`.
- Server actions `addShelfLabel(label: string)` and `removeShelfLabel(label: string)` already exist in `src/lib/actions/settings.ts`.

No schema change, no migration.

## Files to change (exactly two)
1. `src/app/dashboard/settings/lookups/page.tsx` — pass the existing `shelfLabels` down.
2. `src/components/settings/lookups-manager.tsx` — render a new Shelf Labels section.

## Step 1 — Pass the prop
In `src/app/dashboard/settings/lookups/page.tsx`, the page already calls `const settings = await getOrgSettings();` and renders `<LookupsManager .../>`. Add one prop to that element:
```tsx
      <LookupsManager
        bottleSizes={settings.bottleSizes}
        caseSizes={settings.caseSizes}
        categories={settings.categories}
        distinctIngredientCategories={distinctIngCategories}
        shelfLabels={settings.shelfLabels}
      />
```

## Step 2 — Render the section
In `src/components/settings/lookups-manager.tsx`:

a) Add the two server actions to the existing settings import:
```ts
import {
  addBottleSize,
  removeBottleSize,
  addCaseSize,
  removeCaseSize,
  addProductCategory,
  removeProductCategory,
  seedCategoriesFromIngredients,
  addShelfLabel,
  removeShelfLabel,
} from "@/lib/actions/settings";
```

b) Add a `Bookmark` icon to the existing lucide import:
```ts
import { Plus, Trash2, Wine, Package, Tag, Sparkles, Bookmark } from "lucide-react";
```

c) Add `shelfLabels` to the component props (type and destructure):
```ts
export function LookupsManager({
  bottleSizes,
  caseSizes,
  categories,
  distinctIngredientCategories,
  shelfLabels,
}: {
  bottleSizes: number[];
  caseSizes: number[];
  categories: string[];
  distinctIngredientCategories: string[];
  shelfLabels: string[];
}) {
```

d) Add a state field next to the other `new...` states:
```ts
  const [newShelfLabel, setNewShelfLabel] = useState("");
```

e) Add a handler next to `handleAddCategory`:
```ts
  async function handleAddShelfLabel(e: React.FormEvent) {
    e.preventDefault();
    setError("");
    if (!newShelfLabel.trim()) {
      setError("Shelf label is required");
      return;
    }
    const result = await addShelfLabel(newShelfLabel);
    if (result?.error) setError(result.error);
    else setNewShelfLabel("");
  }
```

f) Add a new `<section>` inside the returned markup, right AFTER the Product Categories `</section>` and before the closing `</div>` of the outer `<div className="space-y-6">`. Mirror the Product Categories pattern (text input + chips):
```tsx
      {/* Shelf Labels */}
      <section className="bg-white border border-[var(--line)] rounded-xl overflow-hidden">
        <div className="px-4 py-3 border-b border-[var(--line)] flex items-center gap-2">
          <Bookmark className="w-5 h-5 text-[var(--brand-olive)]" />
          <h2 className="font-semibold">Shelf Labels</h2>
          <span className="text-xs text-[var(--ink-muted)]">({shelfLabels.length})</span>
        </div>
        <div className="p-4">
          <p className="text-xs text-[var(--ink-muted)] mb-3">
            Labels for where a product physically lives (e.g. Bar Top - Left, BTG Fridge, Liquor Room)
          </p>
          <form onSubmit={handleAddShelfLabel} className="flex gap-2 mb-3">
            <input
              type="text"
              value={newShelfLabel}
              onChange={(e) => setNewShelfLabel(e.target.value)}
              placeholder="e.g. Red Wine Cellar"
              className="flex-1 px-3 py-2 bg-[var(--brand-cream)] border border-[var(--line)] rounded-lg text-[var(--brand-brown)] placeholder-[var(--ink-muted)] focus:outline-none focus:ring-2 focus:ring-[var(--brand-olive)]"
            />
            <button
              type="submit"
              className="flex items-center gap-1 px-4 py-2 bg-[var(--brand-olive)] hover:bg-[var(--brand-olive)] text-white rounded-lg text-sm font-medium transition-colors"
            >
              <Plus className="w-4 h-4" />
              Add
            </button>
          </form>
          {shelfLabels.length === 0 ? (
            <p className="text-sm text-[var(--ink-muted)] italic">No shelf labels yet</p>
          ) : (
            <div className="flex flex-wrap gap-2">
              {shelfLabels.map((label) => (
                <div
                  key={label}
                  className="flex items-center gap-1 bg-[var(--brand-cream)] rounded-full pl-3 pr-1 py-1 text-sm"
                >
                  <span>{label}</span>
                  <button
                    onClick={async () => {
                      if (confirm(`Remove "${label}" from the list?`)) {
                        await removeShelfLabel(label);
                      }
                    }}
                    className="p-1 text-[var(--ink-muted)] hover:text-red-600"
                  >
                    <Trash2 className="w-3 h-3" />
                  </button>
                </div>
              ))}
            </div>
          )}
        </div>
      </section>
```

## Step 3 — Build check
```
npm run build
```
Confirm it compiles (runs `prisma generate && next build`). Pre-existing unrelated findings elsewhere are fine; your two files should introduce no new errors.

## Step 4 — Commit and deploy
Stage ONLY the two files, then confirm `git status` shows only them staged (the working tree may hold unrelated WIP — be surgical, unstage anything else):
```
git add src/app/dashboard/settings/lookups/page.tsx src/components/settings/lookups-manager.tsx
git commit -m "Add Shelf Labels manager to Settings > Lookup Values"
git push origin main
```

## Step 5 — Verify on the live site
Open the beverage app → Settings → Lookup Values → scroll to **Shelf Labels**. Add a label (e.g. "Bar Top - Left"), confirm it appears as a chip, reload to confirm it persisted, then remove it and confirm it's gone.

## Notes
- No schema migration. Do NOT run `prisma migrate` / `prisma db push`.
- Once verified, mark TODO item "Shelf Label Creator in Settings" as done.
- Follow-up (separate task, not this prompt): wire these shelf labels into the product form's shelf dropdown so products can be assigned to them.
