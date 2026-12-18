# Ordering Mode Toggle (Single vs Multiple Locations) — Code Mode Prompt

Copy everything in the box below into Code Mode, running in `C:\Sophra\beverage-management`.

---

You are in the repo `C:\Sophra\beverage-management` (Next.js 16 + Prisma; deploys from GitHub `Refettugay/Meyhouse-Wine-Tools`, branch `main`, which auto-deploys to the live Vercel site).

## Goal
Add a visible UI control on the ordering screen that lets a user switch the org between **Single Location** ordering (each store orders on its own) and **Multiple Locations** ordering (one merged cart across all stores).

The behavior already exists — it's driven by the `Organization.useMergedOrderCart` boolean, which is already read in `src/app/dashboard/products/page.tsx` and passed into `UnifiedProductsPage`, where it controls the cart contents and the cart button label ("Order Cart" vs "Merged Order Cart"). The ONLY thing missing is a way to flip that flag from the UI. Today it can only be changed directly in the database.

This is app code only — **no schema change and no migration.** The `useMergedOrderCart` column already exists on the `Organization` table (`Boolean @default(false)`).

## Files to change (exactly two)
1. `src/lib/actions/settings.ts` — a server action to persist the flag.
2. `src/components/product/unified-products-page.tsx` — a segmented Single/Multiple control in the ordering toolbar.

## Step 1 — Server action (idempotent)
In `src/lib/actions/settings.ts`, ensure this exported action exists. It may already be present from earlier work — if so, leave it as-is and do not duplicate it. If it is missing, add it right after the `revalidateAll()` helper:

```ts
// Ordering mode: false = single-location (each store orders on its own),
// true = multi-location (one merged cart across all stores).
export async function setUseMergedOrderCart(value: boolean) {
  const orgId = await getOrganizationId();
  await prisma.organization.update({
    where: { id: orgId },
    data: { useMergedOrderCart: value },
  });
  revalidatePath("/dashboard/products");
  revalidatePath("/dashboard/inventory/orders/merged");
  return { success: true };
}
```

(`prisma`, `getOrganizationId`, and `revalidatePath` are already imported at the top of that file.)

## Step 2 — UI control in the ordering toolbar
Edit `src/components/product/unified-products-page.tsx` (a `"use client"` component):

a) Add `useTransition` to the existing React import:
```ts
import { useState, useMemo, useCallback, useRef, useEffect, useLayoutEffect, useTransition } from "react";
```

b) Import the server action alongside the existing settings import:
```ts
import { addBottleSize, setUseMergedOrderCart } from "@/lib/actions/settings";
```

c) Just after these existing lines near the top of the component body:
```ts
  const canApprove = canApproveOrders({ role });
  const router = useRouter();
  const searchParams = useSearchParams();
```
add optimistic state + a handler:
```ts
  // Ordering mode toggle (single vs multi-location). Optimistic local state
  // drives the control instantly; the server action persists it and
  // router.refresh() re-syncs the useMergedOrderCart prop (which the cart logic reads).
  const [mergedOptimistic, setMergedOptimistic] = useState(useMergedOrderCart);
  const [orderModePending, startOrderModeTransition] = useTransition();
  useEffect(() => {
    setMergedOptimistic(useMergedOrderCart);
  }, [useMergedOrderCart]);
  const changeOrderMode = (merged: boolean) => {
    if (merged === mergedOptimistic || orderModePending) return;
    setMergedOptimistic(merged);
    startOrderModeTransition(async () => {
      await setUseMergedOrderCart(merged);
      router.refresh();
    });
  };
```

d) In the ordering toolbar, place the segmented control immediately BEFORE the "Email Approved Orders" button. Find this block:
```tsx
              {mode === "ordering" && (
                <>
                  {canApprove && (
```
and insert the control right after the `<>`:
```tsx
              {mode === "ordering" && (
                <>
                  {/* Ordering mode: Single vs Multiple locations. Persists to the
                      org setting; the cart re-computes as merged/per-store. */}
                  <div
                    className="inline-flex rounded-lg border border-[var(--line)] overflow-hidden text-sm font-medium"
                    role="group"
                    aria-label="Ordering mode"
                  >
                    <button
                      type="button"
                      onClick={() => changeOrderMode(false)}
                      disabled={orderModePending}
                      aria-pressed={!mergedOptimistic}
                      title="Each location orders on its own"
                      className={`px-3 py-2 transition-colors disabled:opacity-60 ${
                        !mergedOptimistic
                          ? "bg-[var(--brand-olive)] text-white"
                          : "bg-[var(--brand-cream)] text-[var(--brand-brown)] hover:bg-[var(--line)]"
                      }`}
                    >
                      Single Location
                    </button>
                    <button
                      type="button"
                      onClick={() => changeOrderMode(true)}
                      disabled={orderModePending}
                      aria-pressed={mergedOptimistic}
                      title="One merged cart across all locations"
                      className={`px-3 py-2 transition-colors disabled:opacity-60 ${
                        mergedOptimistic
                          ? "bg-[var(--brand-olive)] text-white"
                          : "bg-[var(--brand-cream)] text-[var(--brand-brown)] hover:bg-[var(--line)]"
                      }`}
                    >
                      Multiple Locations
                    </button>
                  </div>
                  {canApprove && (
```
Leave the rest of the block (the Email Approved Orders button, the Order Cart button, etc.) unchanged.

## Step 3 — Build check
Run the production build locally (this is what Vercel runs):
```
npm run build
```
It runs `prisma generate && next build`. Confirm it compiles. Note: this repo already has some unrelated pre-existing `tsc` findings that do not break `next build`; the criterion is that `npm run build` succeeds and your two changed files introduce no new errors.

## Step 4 — Commit and deploy
Stage ONLY the two files:
```
git add src/lib/actions/settings.ts src/components/product/unified-products-page.tsx
```
Run `git status` and confirm "Changes to be committed" lists ONLY those two files. If anything else is staged (the working tree may contain unrelated WIP), unstage it — be surgical.

Commit and push (push triggers the Vercel production deploy):
```
git commit -m "Add Single/Multiple Locations ordering-mode toggle on the ordering screen"
git push origin main
```

## Step 5 — Verify on the live site
1. Open the beverage app → Products → **Ordering** mode.
2. Confirm the **Single Location / Multiple Locations** segmented control appears at the left of the toolbar, next to Email Approved Orders, with the correct side highlighted (olive = active).
3. Click **Multiple Locations**: the cart button should relabel to "Merged Order Cart" and the cart should show the merged, cross-location view. Click **Single Location**: it should revert to per-store "Order Cart". Reload the page and confirm the choice persisted.

## Notes
- No schema migration. Do NOT run `prisma migrate` / `prisma db push`. If the build tries to, stop and report.
- This is an org-wide setting: whoever flips it changes the mode for every location and every user in the org. That's intended for now; if you want it limited to managers/admins later, wrap the control in the same `canApprove` (or a role) check.
- This is a live production app used by staff. A full DB backup from 2026-07-09 is in `C:\Sophra\_backups`; if it's near dinner service, consider deploying during a quiet morning.
