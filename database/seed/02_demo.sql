-- 02_demo.sql  |  "Demo Restoran": invented data only (no real people, vendors, prices or tokens).
-- Gives a fresh clone two stores (one per tip engine), staff, a published week, tip rules,
-- kiosk links and a small beverage catalogue. Run after 01_reference.sql.
--
-- Not created here on purpose: sign-in users. Sign up through the Launcher (or Supabase
-- Dashboard > Authentication) with your own email; the first account becomes the owner via the
-- handle_new_user trigger. Demo staff below are placeholder profiles with no login.

-- ---------------------------------------------------------------- public (Schedule + Tips)
insert into public.locations (id, name, color, sort_order, payroll_anchor_start) values
  ('d0000000-0000-4000-8000-00000000a001', 'Demo Palo Alto', '#4A5D27', 1, date_trunc('week', current_date)::date - 5),
  ('d0000000-0000-4000-8000-00000000a002', 'Demo Meze Kebab', '#3D2614', 2, date_trunc('week', current_date)::date - 5);

insert into public.positions (id, name, color, sort_order) values
  ('d0000000-0000-4000-8000-00000000b001', 'Hostess', '#F4CCCC', 10),
  ('d0000000-0000-4000-8000-00000000b002', 'Server', '#CFE2F3', 20),
  ('d0000000-0000-4000-8000-00000000b003', 'SA', '#FFF2CC', 30),
  ('d0000000-0000-4000-8000-00000000b004', 'Bartender Core', '#FFD966', 40),
  ('d0000000-0000-4000-8000-00000000b005', 'Expo', '#D9EAD3', 50),
  ('d0000000-0000-4000-8000-00000000b006', 'Stocker', '#EAD1DC', 60);

insert into public.profiles (id, full_name, role, email, is_placeholder, active) values
  ('d0000000-0000-4000-8000-00000000c001', 'Demo Manager',   'manager', 'demo.manager@example.invalid',   true, true),
  ('d0000000-0000-4000-8000-00000000c002', 'Demo Server 1',  'staff',   'demo.server1@example.invalid',   true, true),
  ('d0000000-0000-4000-8000-00000000c003', 'Demo Server 2',  'staff',   'demo.server2@example.invalid',   true, true),
  ('d0000000-0000-4000-8000-00000000c004', 'Demo Assistant', 'staff',   'demo.assistant@example.invalid', true, true),
  ('d0000000-0000-4000-8000-00000000c005', 'Demo Bartender', 'staff',   'demo.bartender@example.invalid', true, true),
  ('d0000000-0000-4000-8000-00000000c006', 'Demo Host',      'staff',   'demo.host@example.invalid',      true, true),
  ('d0000000-0000-4000-8000-00000000c007', 'Demo Expo',      'staff',   'demo.expo@example.invalid',      true, true);

insert into public.profile_locations (user_id, location_id)
select p.id, l.id from public.profiles p cross join public.locations l
where p.id::text like 'd0000000-0000-4000-8000-00000000c%' and l.name = 'Demo Palo Alto';

insert into public.profile_positions (user_id, position_id, is_primary) values
  ('d0000000-0000-4000-8000-00000000c002', 'd0000000-0000-4000-8000-00000000b002', true),
  ('d0000000-0000-4000-8000-00000000c003', 'd0000000-0000-4000-8000-00000000b002', true),
  ('d0000000-0000-4000-8000-00000000c004', 'd0000000-0000-4000-8000-00000000b003', true),
  ('d0000000-0000-4000-8000-00000000c005', 'd0000000-0000-4000-8000-00000000b004', true),
  ('d0000000-0000-4000-8000-00000000c006', 'd0000000-0000-4000-8000-00000000b001', true),
  ('d0000000-0000-4000-8000-00000000c007', 'd0000000-0000-4000-8000-00000000b005', true);

-- A published Dinner week (Mon-Sun of the current week) for the five floor staff at Demo Palo Alto.
insert into public.shifts (user_id, position_id, shift_date, start_time, end_time, published, location_id, shift_type)
select pp.user_id, pp.position_id, d::date, time '16:15', time '22:30', true,
       'd0000000-0000-4000-8000-00000000a001', 'Dinner'
from public.profile_positions pp
cross join generate_series(date_trunc('week', current_date), date_trunc('week', current_date) + interval '6 days', interval '1 day') d
where pp.user_id::text like 'd0000000-0000-4000-8000-00000000c%' and pp.user_id <> 'd0000000-0000-4000-8000-00000000c007';

-- Tip rules: Palo Alto engine for store 1, Meze engine for store 2.
insert into public.tip_rules (location_id, kitchen_pct, server_multiplier, frequency, anchor, position_role_map, calc_model) values
  ('d0000000-0000-4000-8000-00000000a001', 5, 1.5, 'biweekly', 6,
   '{"Server":"server","SA":"support","Stocker":"stock","Expo":"expo","Bartender Core":"bartender","Hostess":"host"}'::jsonb, 'palo_alto'),
  ('d0000000-0000-4000-8000-00000000a002', 5, 1.5, 'biweekly', 6,
   '{"Server":"server","SA":"support","Hostess":"support","Bartender Core":"support"}'::jsonb, 'meze');

-- Kiosk (iPad) links. Random per install, so a clone never shares tokens with another.
insert into public.tip_entry_links (location_id, token) values
  ('d0000000-0000-4000-8000-00000000a001', replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '')),
  ('d0000000-0000-4000-8000-00000000a002', replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''));

-- ---------------------------------------------------------------- beverage
insert into beverage."Organization" (id, name, slug, "updatedAt") values
  ('demo-org', 'Demo Restoran', 'demo-restoran', now());

insert into beverage."Location" (id, "organizationId", name, "sortOrder", "scheduleLocationId") values
  ('demo-loc-pa', 'demo-org', 'Demo Palo Alto',  1, 'd0000000-0000-4000-8000-00000000a001'),
  ('demo-loc-mz', 'demo-org', 'Demo Meze Kebab', 2, 'd0000000-0000-4000-8000-00000000a002');

insert into beverage."StorageArea" (id, "organizationId", "locationId", name, "sortOrder") values
  ('demo-area-bar',  'demo-org', 'demo-loc-pa', 'Bar',  1),
  ('demo-area-cage', 'demo-org', 'demo-loc-pa', 'Cage', 2);

insert into beverage."Category" (id, "organizationId", name, "sortOrder") values
  ('demo-cat-classics', 'demo-org', 'Classics', 1);

insert into beverage."Vendor" (id, "organizationId", name, "updatedAt") values
  ('demo-vendor-1', 'demo-org', 'Demo Wine and Spirits Co.', now());

insert into beverage."Ingredient" (id, "organizationId", name, type, "productType", "baseUnitCode", "countUnitCode", "bottleCostCents", "bottleSizeMl", vendor, "vendorId", "updatedAt") values
  ('demo-ing-vodka',   'demo-org', 'Demo Vodka',          'LIQUID', 'SPIRIT', 'ml', 'bottle', 2200, 750, 'Demo Wine and Spirits Co.', 'demo-vendor-1', now()),
  ('demo-ing-gin',     'demo-org', 'Demo Gin',            'LIQUID', 'SPIRIT', 'ml', 'bottle', 2400, 750, 'Demo Wine and Spirits Co.', 'demo-vendor-1', now()),
  ('demo-ing-vermouth','demo-org', 'Demo Dry Vermouth',   'LIQUID', 'SPIRIT', 'ml', 'bottle', 1400, 750, 'Demo Wine and Spirits Co.', 'demo-vendor-1', now()),
  ('demo-ing-red',     'demo-org', 'Demo House Red 750',  'LIQUID', 'WINE',   'ml', 'bottle', 900,  750, 'Demo Wine and Spirits Co.', 'demo-vendor-1', now());

insert into beverage."InventoryItem" (id, "organizationId", "locationId", "ingredientId", "storageAreaId", "parLevel", "currentStock", "lastCountedAt", "updatedAt") values
  ('demo-inv-vodka',    'demo-org', 'demo-loc-pa', 'demo-ing-vodka',    'demo-area-bar',  6, 4, now() - interval '3 days', now()),
  ('demo-inv-gin',      'demo-org', 'demo-loc-pa', 'demo-ing-gin',      'demo-area-bar',  4, 2, now() - interval '3 days', now()),
  ('demo-inv-vermouth', 'demo-org', 'demo-loc-pa', 'demo-ing-vermouth', 'demo-area-cage', 2, 1, now() - interval '3 days', now()),
  ('demo-inv-red',      'demo-org', 'demo-loc-pa', 'demo-ing-red',      'demo-area-cage', 12, 9, now() - interval '3 days', now());

insert into beverage."Recipe" (id, "organizationId", "categoryId", name, "portionCount", "updatedAt") values
  ('demo-recipe-martini', 'demo-org', 'demo-cat-classics', 'Demo Martini', 1, now());
insert into beverage."RecipeIngredient" (id, "recipeId", "ingredientId", amount, unit, "sortOrder") values
  ('demo-ri-1', 'demo-recipe-martini', 'demo-ing-gin', 2.5, 'OZ', 0),
  ('demo-ri-2', 'demo-recipe-martini', 'demo-ing-vermouth', 0.5, 'OZ', 1);

-- Sales import sample: one snapshot starting after the demo counts so theoretical usage is non-zero.
insert into beverage."SalesSnapshot" (id, "organizationId", "locationId", "periodStart", "periodEnd", source, "sourceFilename", "totalQtySold", "totalNetCents", "itemsMatched", "itemsUnmatched") values
  ('demo-sales-1', 'demo-org', 'demo-loc-pa', now() - interval '2 days', now() - interval '1 day', 'CSV_UPLOAD', 'demo', 40, 52000, 1, 0);
insert into beverage."SalesItemSale" (id, "snapshotId", "rawItemName", "qtySold", "netCents", "matchedRecipeId", "matchConfidence") values
  ('demo-sale-1', 'demo-sales-1', 'Demo Martini', 40, 52000, 'demo-recipe-martini', 1);

insert into beverage."OrderCountLink" ("locationId", token) values
  ('demo-loc-pa', replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', '')),
  ('demo-loc-mz', replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''));

insert into beverage.bar_recipe_link (id, token) values (1, replace(gen_random_uuid()::text, '-', ''));
insert into beverage.bar_recipe (id, name, category) values ('demo-martini', 'Demo Martini', 'classic');
insert into beverage.bar_recipe_ingredient (recipe_id, sort_order, name, qty, unit) values
  ('demo-martini', 0, '{"en":"Gin"}'::jsonb, 2.5, 'oz'),
  ('demo-martini', 1, '{"en":"Dry vermouth"}'::jsonb, 0.5, 'oz');
