-- seed_sanity.sql  |  CI: proves reference + demo data landed (run after the bootstrap).
-- Aborts with the first failing check. Counts are exact on purpose: a changed seed must update this file.
do $t$
declare
  checks constant text[][] := array[
    ['public.feature_permissions', '21'],
    ['beverage."Unit"',            '37'],
    ['public.shift_types',         '10'],
    ['public.shift_color_settings','1'],
    ['public.locations',           '2'],
    ['public.positions',           '6'],
    ['public.profiles',            '7'],
    ['public.tip_rules',           '2'],
    ['public.tip_entry_links',     '2'],
    ['beverage."Organization"',    '1'],
    ['beverage."Location"',        '2'],
    ['beverage."Ingredient"',      '4'],
    ['beverage."OrderCountLink"',  '2'],
    ['beverage.bar_recipe_link',   '1']
  ];
  i int; n bigint;
begin
  for i in 1 .. array_length(checks, 1) loop
    execute 'select count(*) from ' || checks[i][1] into n;
    if n <> checks[i][2]::bigint then
      raise exception 'seed check failed: % has % rows, expected %', checks[i][1], n, checks[i][2];
    end if;
  end loop;

  -- 7 days x 5 floor staff
  select count(*) into n from public.shifts;
  if n <> 35 then raise exception 'seed check failed: public.shifts has % rows, expected 35', n; end if;

  -- the two stores use different tip engines
  select count(distinct calc_model) into n from public.tip_rules;
  if n <> 2 then raise exception 'seed check failed: expected both palo_alto and meze tip rules'; end if;

  -- cross-schema link (no FK by design) resolves for every beverage location
  select count(*) into n from beverage."Location" b left join public.locations l on l.id = b."scheduleLocationId" where l.id is null;
  if n <> 0 then raise exception 'seed check failed: % beverage locations do not link to public.locations', n; end if;

  raise notice 'seed sanity ok';
end
$t$;
