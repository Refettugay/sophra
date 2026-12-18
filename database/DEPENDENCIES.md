# How the data connects

English map of what depends on what. Source: the live database and the code, 2026-12-07 (Turkish original: `docs/25`). Use it before changing a table, adding a restaurant, or removing data.

## The four links that hold everything together

1. **Person** - `public.profiles.id` equals `auth.users.id`. Created by trigger `on_auth_user_created` -> `handle_new_user()`. It is **not** a foreign key (the trigger copies the id). Every app identifies people here. The first account on an empty database becomes `owner`.
2. **Location** - `public.locations.id`. Beverage locations point to it through `beverage."Location"."scheduleLocationId"`. **No foreign key exists**; it is a plain value. A wrong value fails silently.
3. **Position** - `public.positions.id`. Bar recipe access (`beverage.position_recipe_access`) uses it.
4. **Kiosk tokens** - `public.tip_entry_links` (Team Kiosk), `beverage."OrderCountLink"` (Beverage Kiosk), `beverage.bar_recipe_link` (Bar Recipe Book). A token in a URL is the only credential for opening a kiosk; PINs identify the person.

```
auth.users --(trigger)--> public.profiles --> profile_app_access / feature_permissions --> Launcher icons
                              |
   public.locations <---- beverage."Location".scheduleLocationId (no FK)
        |                                  |
   Schedule -> Tips                  Beverage Tool -> Kiosk, Bar Recipes
        |
   Team Kiosk (tip_entry_links)       public.positions --> beverage.position_recipe_access
```

## By tool

**Schedule (public)**
- Per location: `shifts`, `requests`, `daily_lineups`, `schedule_template_*`, `location_closed_days`, `closed_day_removed_shifts`, `special_events`, `lineup_labor_budgets`, `lineup_labor_targets`, `ai_proposals`.
- Per person: `profile_locations`, `profile_positions`, `profile_traits`, `staff_weekly_availability`, `staff_compensation`, `pairing_notes`, `lineup_call_ins`, `lineup_call_offs`, `schedule_publishes`.
- Restaurant-wide (no location column): `positions`, `shift_types`, `shift_color_settings`, `scheduling_rules`, `position_shift_templates`, `position_app_defaults`.

**Tips (public, inside the Schedule app)**
- All per location: `tip_rules` (`calc_model` = `palo_alto` or `meze`, rates, role and position maps, PDR and lunch rules), `tip_periods`, `tip_day_approvals`, `tip_period_adjustments`, `tip_period_toast_totals`, `tip_position_class`, `tip_entry_notes`, `tip_input_log`, `tip_input_audit`.
- Shifts are read from `shifts` and `daily_lineups` in code; there is no join table.
- Writers are SQL functions (`tip_set_*`) callable **only by `service_role`**.

**Team Kiosk (`/tip-entry/[token]`)**
- `tip_entry_links` (one token per location), `person_pins`, `person_pin_log`, `clock_fix_requests`, `clock_fix_request_log`, side duties (`duty_lists`, `duty_tasks`, `duty_roles`, `position_duty_role`, `shift_duty_stations`, `duty_signoffs`, `duty_low_flags`, `duty_fallback_rules`).

**Beverage Tool (schema `beverage`)**
- `"Organization"`: one row; the code always takes the oldest.
- Per organization: `Category`, `Ingredient`, `ProductSKU`, `Vendor`, `Recipe`, `Location`, `KioskPermission`, `approved_order`, `budget_month`, `Membership`, `Invitation`.
- Per organization and location: `InventoryItem`, `StorageArea`, `OrderList`, `OrderCountEntry`, `OrderStaffRequest`, `OrderEmail`, `OrderActivityLog`, `SalesSnapshot`, `CoverSnapshot`, `KioskItemFlag`, `order_cart_line`, `order_history_entry`, `budget_invoice`.
- No organization column (reach it through a parent): `OrderListItem`, `StockCount`, `IngredientPrice`, `RecipeIngredient`, `SalesItemSale`, `SalesMenuGroupSale`, `VendorRep`, `VendorRepLocation`, `order_cart_source`, `order_ordered_event`.
- Links into `public`: `Location.scheduleLocationId`; `OrderingStoreScope.profileId`, `order_cart_presence.user_id`, `approved_order.approved_by_id` point at profiles (no FKs); `public.staff_ordering_access` (person x location).

**Bar Recipe Book**: `bar_recipe`, `bar_recipe_ingredient`, `bar_recipe_change_log`, `bar_recipe_link` (one group link). No organization or location column; the stores are hard-coded in code (`meyhouse`, `meze-kebab`).

**Launcher**: `profiles.role`, `profile_app_access`, `profile_feature_overrides`, `feature_permissions`, `position_app_defaults` decide which icons show. `invites`, `password_resets`. Leavers: `profile_offboard_snapshots` + function `archive_team_member`.

## Things to know before changing data

| Topic | Fact |
|---|---|
| Offboarding | Trigger `profiles_offboard_auth_lock` writes to `auth.users` (`banned_until`) and deletes `auth.sessions` / `auth.refresh_tokens` rows. The CI stub provides those tables |
| Multi-restaurant | Today single-tenant. Making it multi-restaurant needs `organization_id` on locations and the restaurant-wide tables, plus a membership table (plan: `docs/24`) |
| Reference data | `feature_permissions`, `beverage."Unit"`, `shift_types`, `shift_color_settings` are required by the apps; they ship in `seed/01_reference.sql`, not in the demo |
| Realtime | 10 tables are in publication `supabase_realtime` (duties, lineup call-ins/offs, labor budgets/targets, bulk ops) |
| Storage | One private bucket `bar-recipe-photos` (2 MB, jpeg). There are no `storage.objects` policies; access is by signed URL from the server |
