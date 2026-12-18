-- SQL-language functions are checked at creation; they reference each other in no particular order.
set local check_function_bodies = off;

-- 50_functions.sql  |  phase 50: functions (51), public + beverage
-- Generated from the live catalog (2026-12-08). Do not hand-edit: see database/README.md, "Refreshing the snapshot".

CREATE OR REPLACE FUNCTION public.clock_fix_before_insert()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  new.person_name := coalesce((select nullif(btrim(full_name), '') from public.profiles where id = new.person_id), 'Unnamed');
  new.status := 'pending';
  new.manager_note := null;
  new.resolved_by := null;
  new.resolved_by_name := null;
  new.resolved_at := null;
  new.created_at := now();
  new.updated_at := now();
  return new;
end $function$
;

CREATE OR REPLACE FUNCTION public.clock_fix_after_write()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if tg_op = 'INSERT' then
    insert into public.clock_fix_request_log (request_id, action, actor_id, actor_name)
    values (new.id, 'submitted', new.person_id, new.person_name);
  elsif new.status is distinct from old.status then
    insert into public.clock_fix_request_log (request_id, action, note, actor_id, actor_name)
    values (new.id, case when new.status = 'pending' then 'undo' else new.status end,
            new.manager_note, auth.uid(), new.resolved_by_name);
  end if;
  return null;
end $function$
;

CREATE OR REPLACE FUNCTION public.clock_fix_block_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  raise exception '%: % is not allowed', tg_table_name, lower(tg_op);
end $function$
;

CREATE OR REPLACE FUNCTION public.tip_adj_merge(p_stored jsonb, p_base jsonb, p_next jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
declare
  s   jsonb := case when jsonb_typeof(p_stored) = 'object' then p_stored else '{}'::jsonb end;
  b   jsonb := case when jsonb_typeof(p_base)   = 'object' then p_base   else '{}'::jsonb end;
  n   jsonb := case when jsonb_typeof(p_next)   = 'object' then p_next   else '{}'::jsonb end;
  v_out jsonb := s;
  k   text;
  ek  text;
  bv  jsonb;
  nv  jsonb;
  sv  jsonb;
  m   jsonb;
  arr jsonb;
  el  jsonb;
begin
  for k in select jsonb_object_keys(b) union select jsonb_object_keys(n) loop
    if k in ('shifts', 'buyoutMoney') then continue; end if;
    bv := b -> k;
    nv := n -> k;
    sv := s -> k;
    if bv is not distinct from nv then continue; end if;

    if nv is null then
      v_out := v_out - k;

    elsif jsonb_typeof(nv) = 'object'
      and (bv is null or jsonb_typeof(bv) = 'object')
      and (sv is null or jsonb_typeof(sv) = 'object') then
      m := coalesce(sv, '{}'::jsonb);
      bv := coalesce(bv, '{}'::jsonb);
      for ek in select jsonb_object_keys(bv) union select jsonb_object_keys(nv) loop
        if (bv -> ek) is not distinct from (nv -> ek) then continue; end if;
        if (nv -> ek) is null then m := m - ek;
        else m := jsonb_set(m, array[ek], nv -> ek, true);
        end if;
      end loop;
      v_out := jsonb_set(v_out, array[k], m, true);

    elsif jsonb_typeof(nv) = 'array'
      and (bv is null or jsonb_typeof(bv) = 'array')
      and (sv is null or jsonb_typeof(sv) = 'array') then
      bv := coalesce(bv, '[]'::jsonb);
      arr := '[]'::jsonb;
      for el in select value from jsonb_array_elements(coalesce(sv, '[]'::jsonb)) loop
        if exists (select 1 from jsonb_array_elements(bv) x where x.value = el)
           and not exists (select 1 from jsonb_array_elements(nv) x where x.value = el) then continue; end if;
        arr := arr || jsonb_build_array(el);
      end loop;
      for el in select value from jsonb_array_elements(nv) loop
        if not exists (select 1 from jsonb_array_elements(bv) x where x.value = el)
           and not exists (select 1 from jsonb_array_elements(arr) x where x.value = el) then
          arr := arr || jsonb_build_array(el);
        end if;
      end loop;
      v_out := jsonb_set(v_out, array[k], arr, true);

    else
      v_out := jsonb_set(v_out, array[k], nv, true);
    end if;
  end loop;
  return v_out;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.tip_save_adjustments(p_location uuid, p_period_start date, p_period_end date, p_rest jsonb, p_base jsonb DEFAULT NULL::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_status text;
  v_cur    jsonb;
  v_new    jsonb;
begin
  insert into public.tip_periods (location_id, period_start, period_end, status, frequency, shifts_json)
  values (p_location, p_period_start, p_period_end, 'open', 'biweekly', '{}'::jsonb)
  on conflict (location_id, period_start) do nothing;

  select status, shifts_json into v_status, v_cur
  from public.tip_periods
  where location_id = p_location and period_start = p_period_start
  for update;

  if v_status = 'finalized' then
    return jsonb_build_object('ok', true, 'skipped', 'finalized');
  end if;

  v_cur := case when jsonb_typeof(v_cur) = 'object' then v_cur else '{}'::jsonb end;
  if p_base is null then
    v_new := (case when jsonb_typeof(p_rest) = 'object' then p_rest else '{}'::jsonb end);
  else
    v_new := public.tip_adj_merge(v_cur, p_base, p_rest);
  end if;
  v_new := v_new - 'shifts' - 'buyoutMoney';
  if v_cur ? 'shifts' then
    v_new := v_new || jsonb_build_object('shifts', v_cur -> 'shifts');
  end if;
  if v_cur ? 'buyoutMoney' then
    v_new := v_new || jsonb_build_object('buyoutMoney', v_cur -> 'buyoutMoney');
  end if;

  update public.tip_periods
  set shifts_json = v_new, period_end = p_period_end, status = 'open',
      frequency = 'biweekly', updated_at = now()
  where location_id = p_location and period_start = p_period_start;

  return jsonb_build_object('ok', true);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.recipe_access_positions()
 RETURNS TABLE(position_id uuid, enabled boolean, updated_by_name text, updated_at timestamp with time zone)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select a.position_id, a.enabled, a.updated_by_name, a.updated_at from beverage.position_recipe_access a
$function$
;

CREATE OR REPLACE FUNCTION public.set_position_recipe_access(p_position_id uuid, p_enabled boolean, p_actor_id uuid, p_actor_name text)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  insert into beverage.position_recipe_access (position_id, enabled, updated_by, updated_by_name, updated_at)
  values (p_position_id, p_enabled, p_actor_id, p_actor_name, now())
  on conflict (position_id) do update
    set enabled = excluded.enabled, updated_by = excluded.updated_by,
        updated_by_name = excluded.updated_by_name, updated_at = excluded.updated_at
$function$
;

CREATE OR REPLACE FUNCTION beverage.bar_recipe_change_log_immutable()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  raise exception 'bar_recipe_change_log is append-only (% refused)', tg_op;
end $function$
;

CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  user_count      int;
  initial_role    text;
  initial_name    text;
  placeholder_id  uuid;
  metadata_target uuid;
begin
  begin
    metadata_target := nullif(new.raw_user_meta_data->>'target_profile_id', '')::uuid;
  exception when invalid_text_representation then
    metadata_target := null;
  end;

  if metadata_target is not null then
    select id into placeholder_id
    from public.profiles
    where id = metadata_target and is_placeholder = true
    limit 1;
  end if;

  if placeholder_id is null then
    select id into placeholder_id
    from public.profiles
    where lower(email) = lower(new.email)
      and is_placeholder = true
    limit 1;
  end if;

  if placeholder_id is not null then
    perform set_config('sophra.profile_merge', 'on', true);
    update public.profiles
      set id             = new.id,
          is_placeholder = false,
          email          = coalesce(new.email, email),
          full_name      = coalesce(
                             nullif(full_name, ''),
                             new.raw_user_meta_data->>'full_name',
                             split_part(new.email, '@', 1)
                           )
      where id = placeholder_id;
    perform set_config('sophra.profile_merge', 'off', true);

    insert into public.staff_compensation (user_id, hourly_rate)
    values (new.id, 0)
    on conflict (user_id) do nothing;

    insert into public.staff_weekly_availability (user_id, day_of_week, lunch, dinner)
    select new.id, dow, true, true
    from generate_series(0, 6) as dow
    on conflict (user_id, day_of_week) do nothing;

    insert into public.profile_app_access (user_id, app, role, granted_at, granted_by)
    select new.id, r.app, r.app_role, now(), null
    from public.resolve_app_access_for(new.id) r
    on conflict (user_id, app) do update
      set role       = excluded.role,
          granted_at = excluded.granted_at,
          granted_by = excluded.granted_by;

    return new;
  end if;

  select count(*) into user_count from public.profiles;
  if user_count = 0 then
    initial_role := 'owner';
  else
    initial_role := 'staff';
  end if;

  initial_name := coalesce(
    new.raw_user_meta_data->>'full_name',
    split_part(new.email, '@', 1)
  );

  insert into public.profiles (id, full_name, email, role)
  values (new.id, initial_name, new.email, initial_role)
  on conflict (id) do nothing;

  insert into public.staff_compensation (user_id, hourly_rate)
  values (new.id, 0)
  on conflict (user_id) do nothing;

  insert into public.staff_weekly_availability (user_id, day_of_week, lunch, dinner)
  select new.id, dow, true, true
  from generate_series(0, 6) as dow
  on conflict (user_id, day_of_week) do nothing;

  insert into public.profile_app_access (user_id, app, role, granted_at, granted_by)
  select new.id, r.app, r.app_role, now(), null
  from public.resolve_app_access_for(new.id) r
  on conflict (user_id, app) do nothing;

  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.is_manager()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists(
    select 1 from public.profiles
    where id = auth.uid()
      and role in ('owner', 'manager', 'supervisor')
      and offboarded_at is null
      and deleted_at is null
  );
$function$
;

CREATE OR REPLACE FUNCTION public.tip_meze_guard(p_location uuid, p_period_start date, p_period_end date, p_date date, p_meal text, p_subject text, p_actor_kind text)
 RETURNS text
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_model  text;
  v_freq   text;
  v_status text;
begin
  if p_meal is not null and not public.tip_meal_ok(p_location, p_date, p_meal) then
    return 'bad_meal';
  end if;
  if p_actor_kind is null or p_actor_kind not in ('employee', 'manager') then
    return 'bad_actor';
  end if;
  if p_subject is not null
     and lower(p_subject) !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return 'bad_subject';
  end if;
  if p_date is null or p_date < p_period_start or p_date > p_period_end then
    return 'bad_date';
  end if;

  select calc_model, frequency into v_model, v_freq
  from public.tip_rules where location_id = p_location;
  if not found or coalesce(v_model, 'meze') <> 'meze' then
    return 'bad_location';
  end if;

  insert into public.tip_periods (location_id, period_start, period_end, status, frequency, shifts_json)
  values (p_location, p_period_start, p_period_end, 'open', coalesce(v_freq, 'biweekly'), '{}'::jsonb)
  on conflict (location_id, period_start) do nothing;

  select status into v_status
  from public.tip_periods
  where location_id = p_location and period_start = p_period_start
  for update;

  if v_status = 'finalized' then
    return 'period_finalized';
  end if;
  if exists (
    select 1 from public.location_closed_days
    where location_id = p_location and closed_date = p_date
  ) then
    return 'day_closed';
  end if;
  if exists (
    select 1 from public.tip_day_approvals
    where location_id = p_location and period_start = p_period_start
      and business_date = p_date and approved_at is not null
  ) then
    return 'day_approved';
  end if;
  return null;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.tip_set_meze_cell(p_location uuid, p_period_start date, p_period_end date, p_date date, p_meal text, p_subject text, p_field text, p_value numeric, p_actor uuid, p_actor_name text, p_actor_kind text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_err      text;
  v_json     jsonb;
  v_key      text := to_char(p_date, 'YYYY-MM-DD') || '|' || coalesce(p_meal, '');
  v_subject  text := lower(coalesce(p_subject, ''));
  v_jfield   text;
  v_path     text[];
  v_old      numeric;
  v_new      numeric;
  v_has_prov boolean;
  v_changed  boolean;
begin
  v_jfield := case p_field
    when 'net' then 'sales' when 'cc' then 'tips' when 'sc' then 'gratuity' when 'cash' then 'cash'
  end;
  if v_jfield is null then
    return jsonb_build_object('ok', false, 'error', 'bad_field');
  end if;
  if p_value is null or p_value < 0 or p_value >= 10000000 then
    return jsonb_build_object('ok', false, 'error', 'bad_value');
  end if;
  if p_meal is null or (p_meal like 'event:%' and p_field = 'cash' and coalesce(p_value, 0) <> 0) then
    return jsonb_build_object('ok', false, 'error', 'bad_meal');
  end if;

  v_err := public.tip_meze_guard(p_location, p_period_start, p_period_end, p_date, p_meal, v_subject, p_actor_kind);
  if v_err is not null then
    return jsonb_build_object('ok', false, 'error', v_err);
  end if;

  v_new := round(p_value, 2);
  select shifts_json into v_json
  from public.tip_periods
  where location_id = p_location and period_start = p_period_start;
  v_json := case when jsonb_typeof(v_json) = 'object' then v_json else '{}'::jsonb end;

  v_path := array['shiftInputs', v_key, 'serverEntries', v_subject];
  v_old := nullif(v_json #>> (v_path || v_jfield), '')::numeric;

  select exists (
    select 1 from public.tip_input_audit
    where location_id = p_location and period_start = p_period_start
      and business_date = p_date and meal = p_meal
      and subject = v_subject and field = p_field
  ) into v_has_prov;
  v_changed := v_old is distinct from v_new;
  if not v_changed and v_has_prov then
    return jsonb_build_object('ok', true, 'old', v_old, 'new', v_new, 'changed', false);
  end if;

  -- jsonb_set needs every parent to exist already.
  if jsonb_typeof(v_json -> 'shiftInputs') is distinct from 'object' then
    v_json := jsonb_set(v_json, '{shiftInputs}', '{}'::jsonb);
  end if;
  if jsonb_typeof(v_json #> array['shiftInputs', v_key]) is distinct from 'object' then
    v_json := jsonb_set(v_json, array['shiftInputs', v_key], '{"sales":0,"tips":0,"gratuity":0}'::jsonb);
  end if;
  if jsonb_typeof(v_json #> array['shiftInputs', v_key, 'serverEntries']) is distinct from 'object' then
    v_json := jsonb_set(v_json, array['shiftInputs', v_key, 'serverEntries'], '{}'::jsonb);
  end if;
  if jsonb_typeof(v_json #> v_path) is distinct from 'object' then
    v_json := jsonb_set(v_json, v_path, '{"sales":0,"gratuity":0,"tips":0}'::jsonb);
  end if;
  v_json := jsonb_set(v_json, v_path || v_jfield, to_jsonb(v_new));

  update public.tip_periods
  set shifts_json = v_json, updated_at = now()
  where location_id = p_location and period_start = p_period_start;

  insert into public.tip_input_audit as a
    (location_id, period_start, business_date, meal, subject, field,
     entered_by, entered_at, updated_by, updated_at)
  values
    (p_location, p_period_start, p_date, p_meal, v_subject, p_field,
     case when coalesce(v_old, 0) = 0 then p_actor end,
     case when coalesce(v_old, 0) = 0 then now() end,
     case when coalesce(v_old, 0) = 0 then null else p_actor end,
     case when coalesce(v_old, 0) = 0 then null else now() end)
  on conflict (location_id, period_start, business_date, meal, subject, field)
  do update set updated_by = p_actor, updated_at = now();

  insert into public.tip_input_log
    (location_id, period_start, business_date, meal, subject, field, action,
     old_value, new_value, actor_id, actor_name, actor_kind)
  values
    (p_location, p_period_start, p_date, p_meal, v_subject, p_field,
     case when p_actor_kind = 'manager' and coalesce(v_old, 0) <> 0 then 'correction' else 'entry' end,
     v_old, v_new, p_actor, p_actor_name, p_actor_kind);

  return jsonb_build_object('ok', true, 'old', v_old, 'new', v_new, 'changed', true);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.tip_set_meze_person_entry(p_location uuid, p_period_start date, p_period_end date, p_date date, p_meal text, p_subject text, p_net numeric, p_cash numeric, p_sc numeric, p_cc numeric, p_note text, p_actor uuid, p_actor_name text, p_actor_kind text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  r      jsonb;
  fields text[]    := array['net', 'cash', 'sc', 'cc'];
  vals   numeric[] := array[p_net, p_cash, p_sc, p_cc];
  i      int;
begin
  for i in 1 .. 4 loop
    r := public.tip_set_meze_cell(p_location, p_period_start, p_period_end, p_date, p_meal,
                                  p_subject, fields[i], vals[i], p_actor, p_actor_name, p_actor_kind);
    if not coalesce((r ->> 'ok')::boolean, false) then
      if i = 1 then
        return r;
      end if;
      raise exception 'tip_set_meze_person_entry: % failed: %', fields[i], r::text;
    end if;
  end loop;

  insert into public.tip_entry_notes
    (location_id, period_start, business_date, meal, subject, note, updated_by, updated_at)
  values
    (p_location, p_period_start, p_date, p_meal, lower(p_subject),
     left(coalesce(p_note, ''), 500), p_actor, now())
  on conflict (location_id, period_start, business_date, meal, subject)
  do update set note = excluded.note, updated_by = excluded.updated_by, updated_at = now();

  return jsonb_build_object('ok', true);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.tip_set_meze_shift_note(p_location uuid, p_period_start date, p_period_end date, p_date date, p_meal text, p_note text, p_actor uuid, p_actor_name text, p_actor_kind text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_err text;
begin
  if p_meal is null then
    return jsonb_build_object('ok', false, 'error', 'bad_meal');
  end if;
  v_err := public.tip_meze_guard(p_location, p_period_start, p_period_end, p_date, p_meal, null, p_actor_kind);
  if v_err is not null then
    return jsonb_build_object('ok', false, 'error', v_err);
  end if;

  insert into public.tip_entry_notes
    (location_id, period_start, business_date, meal, subject, note, updated_by, updated_at)
  values
    (p_location, p_period_start, p_date, p_meal, 'shift',
     left(coalesce(p_note, ''), 500), p_actor, now())
  on conflict (location_id, period_start, business_date, meal, subject)
  do update set note = excluded.note, updated_by = excluded.updated_by, updated_at = now();

  return jsonb_build_object('ok', true);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.tip_set_meze_role(p_location uuid, p_period_start date, p_period_end date, p_date date, p_meal text, p_subject text, p_role text, p_from text, p_actor uuid, p_actor_name text, p_actor_kind text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_err     text;
  v_json    jsonb;
  v_subject text := lower(coalesce(p_subject, ''));
  v_ovkey   text := to_char(p_date, 'YYYY-MM-DD') || '|' || coalesce(p_meal, '') || '|' || lower(coalesce(p_subject, ''));
  v_new     text := nullif(lower(btrim(coalesce(p_role, ''))), '');
  v_old     text;
begin
  if v_new is not null and v_new not in ('server', 'support') then
    return jsonb_build_object('ok', false, 'error', 'bad_position');
  end if;
  if p_meal is null then
    return jsonb_build_object('ok', false, 'error', 'bad_meal');
  end if;
  v_err := public.tip_meze_guard(p_location, p_period_start, p_period_end, p_date, p_meal, v_subject, p_actor_kind);
  if v_err is not null then
    return jsonb_build_object('ok', false, 'error', v_err);
  end if;

  select shifts_json into v_json
  from public.tip_periods
  where location_id = p_location and period_start = p_period_start;
  v_json := case when jsonb_typeof(v_json) = 'object' then v_json else '{}'::jsonb end;

  v_old := v_json #>> array['kiosk', 'roles', v_ovkey, 'role'];
  if v_old is not distinct from v_new then
    return jsonb_build_object('ok', true, 'changed', false);
  end if;

  if jsonb_typeof(v_json -> 'kiosk') is distinct from 'object' then
    v_json := jsonb_set(v_json, '{kiosk}', '{}'::jsonb);
  end if;
  if jsonb_typeof(v_json #> '{kiosk,roles}') is distinct from 'object' then
    v_json := jsonb_set(v_json, '{kiosk,roles}', '{}'::jsonb);
  end if;

  if v_new is null then
    v_json := v_json #- array['kiosk', 'roles', v_ovkey];
  else
    v_json := jsonb_set(
      v_json, array['kiosk', 'roles', v_ovkey],
      jsonb_build_object(
        'role', v_new,
        -- keep the ORIGINAL "from" across repeated changes
        'from', coalesce(v_json #>> array['kiosk', 'roles', v_ovkey, 'from'], left(coalesce(p_from, ''), 100)),
        'by', p_actor,
        'byName', coalesce(p_actor_name, ''),
        'byKind', p_actor_kind,
        'at', to_char(now() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')
      )
    );
  end if;

  update public.tip_periods
  set shifts_json = v_json, updated_at = now()
  where location_id = p_location and period_start = p_period_start;

  insert into public.tip_input_log
    (location_id, period_start, business_date, meal, subject, field, action,
     old_value, new_value, detail, actor_id, actor_name, actor_kind)
  values
    (p_location, p_period_start, p_date, p_meal, v_subject, 'position', 'position',
     null, null,
     left(coalesce(v_old, nullif(p_from, ''), 'scheduled'), 100) || ' -> ' || coalesce(v_new, 'scheduled'),
     p_actor, p_actor_name, p_actor_kind);

  return jsonb_build_object('ok', true, 'changed', true);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.tip_set_meze_off(p_location uuid, p_period_start date, p_period_end date, p_date date, p_meal text, p_subject text, p_off boolean, p_actor uuid, p_actor_name text, p_actor_kind text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_err     text;
  v_json    jsonb;
  v_subject text := lower(coalesce(p_subject, ''));
  v_ovkey   text := to_char(p_date, 'YYYY-MM-DD') || '|' || coalesce(p_meal, '') || '|' || lower(coalesce(p_subject, ''));
  v_was     boolean;
  v_want    boolean := coalesce(p_off, false);
begin
  if p_meal is null then
    return jsonb_build_object('ok', false, 'error', 'bad_meal');
  end if;
  v_err := public.tip_meze_guard(p_location, p_period_start, p_period_end, p_date, p_meal, v_subject, p_actor_kind);
  if v_err is not null then
    return jsonb_build_object('ok', false, 'error', v_err);
  end if;

  select shifts_json into v_json
  from public.tip_periods
  where location_id = p_location and period_start = p_period_start;
  v_json := case when jsonb_typeof(v_json) = 'object' then v_json else '{}'::jsonb end;

  v_was := jsonb_typeof(v_json #> array['kiosk', 'off', v_ovkey]) = 'object';
  if v_was = v_want then
    return jsonb_build_object('ok', true, 'changed', false);
  end if;

  if jsonb_typeof(v_json -> 'kiosk') is distinct from 'object' then
    v_json := jsonb_set(v_json, '{kiosk}', '{}'::jsonb);
  end if;
  if jsonb_typeof(v_json #> '{kiosk,off}') is distinct from 'object' then
    v_json := jsonb_set(v_json, '{kiosk,off}', '{}'::jsonb);
  end if;

  if v_want then
    v_json := jsonb_set(
      v_json, array['kiosk', 'off', v_ovkey],
      jsonb_build_object(
        'by', p_actor,
        'byName', coalesce(p_actor_name, ''),
        'byKind', p_actor_kind,
        'at', to_char(now() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')
      )
    );
  else
    v_json := v_json #- array['kiosk', 'off', v_ovkey];
  end if;

  update public.tip_periods
  set shifts_json = v_json, updated_at = now()
  where location_id = p_location and period_start = p_period_start;

  insert into public.tip_input_log
    (location_id, period_start, business_date, meal, subject, field, action,
     old_value, new_value, detail, actor_id, actor_name, actor_kind)
  values
    (p_location, p_period_start, p_date, p_meal, v_subject, 'paystatus', 'paystatus',
     null, null,
     case when v_want then 'full -> left_early' else 'left_early -> full' end,
     p_actor, p_actor_name, p_actor_kind);

  return jsonb_build_object('ok', true, 'changed', true);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.tip_save_meze_adjustments(p_location uuid, p_period_start date, p_period_end date, p_frequency text, p_adj jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_model  text;
  v_status text;
  v_cur    jsonb;
  v_new    jsonb;
  v_in     jsonb;
  v_key    text;
  v_val    jsonb;
begin
  select calc_model into v_model from public.tip_rules where location_id = p_location;
  if not found or coalesce(v_model, 'meze') <> 'meze' then
    return jsonb_build_object('ok', false, 'error', 'bad_location');
  end if;

  insert into public.tip_periods (location_id, period_start, period_end, status, frequency, shifts_json)
  values (p_location, p_period_start, p_period_end, 'open', coalesce(p_frequency, 'biweekly'), '{}'::jsonb)
  on conflict (location_id, period_start) do nothing;

  select status, shifts_json into v_status, v_cur
  from public.tip_periods
  where location_id = p_location and period_start = p_period_start
  for update;

  if v_status = 'finalized' then
    return jsonb_build_object('ok', true, 'skipped', 'finalized');
  end if;

  v_cur := case when jsonb_typeof(v_cur) = 'object' then v_cur else '{}'::jsonb end;
  v_new := (case when jsonb_typeof(p_adj) = 'object' then p_adj else '{}'::jsonb end) - 'kiosk';

  -- shiftInputs: the caller's shift-level fields, the DATABASE's serverEntries.
  v_in := '{}'::jsonb;
  if jsonb_typeof(v_new -> 'shiftInputs') = 'object' then
    for v_key, v_val in select key, value from jsonb_each(v_new -> 'shiftInputs') loop
      if jsonb_typeof(v_val) = 'object' then
        v_in := v_in || jsonb_build_object(v_key, v_val - 'serverEntries');
      end if;
    end loop;
  end if;
  if jsonb_typeof(v_cur -> 'shiftInputs') = 'object' then
    for v_key, v_val in select key, value from jsonb_each(v_cur -> 'shiftInputs') loop
      if jsonb_typeof(v_val -> 'serverEntries') = 'object' then
        v_in := v_in || jsonb_build_object(
          v_key,
          coalesce(v_in -> v_key, '{"sales":0,"tips":0,"gratuity":0}'::jsonb)
            || jsonb_build_object('serverEntries', v_val -> 'serverEntries')
        );
      end if;
    end loop;
  end if;
  v_new := v_new || jsonb_build_object('shiftInputs', v_in);

  if v_cur ? 'kiosk' then
    v_new := v_new || jsonb_build_object('kiosk', v_cur -> 'kiosk');
  end if;

  update public.tip_periods
  set shifts_json = v_new, period_end = p_period_end, status = 'open',
      frequency = coalesce(p_frequency, frequency), updated_at = now()
  where location_id = p_location and period_start = p_period_start;

  return jsonb_build_object('ok', true);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.schedule_templates_touch_updated_at()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin
  new.updated_at := now();
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.archive_team_member(p_user_id uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_caller_role text;
  v_target_role text;
  v_deleted_at  timestamptz;
  -- "Today" for the restaurants (all Pacific). Today's shift may already have
  -- been worked, so it stays; only later dates are removed.
  v_today date := (now() at time zone 'America/Los_Angeles')::date;
  v_removed integer;
begin
  if auth.uid() is null then
    raise exception 'Not signed in.';
  end if;
  if not public.is_manager() then
    raise exception 'Only a manager can delete a team member.';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'You can''t delete yourself.';
  end if;

  select role into v_caller_role from public.profiles where id = auth.uid();
  select role, deleted_at into v_target_role, v_deleted_at
    from public.profiles where id = p_user_id for update;
  if not found or v_deleted_at is not null then
    raise exception 'That team member no longer exists.';
  end if;
  if v_target_role = 'owner' and v_caller_role <> 'owner' then
    raise exception 'Only an owner can delete an owner.';
  end if;

  -- Not-yet-happened schedule: gone. Today and everything before: untouched.
  delete from public.shifts
   where user_id = p_user_id and shift_date > v_today;
  get diagnostics v_removed = row_count;

  -- Saved templates must not put the person back on a future week.
  update public.schedule_template_shifts set user_id = null where user_id = p_user_id;

  -- Requests nobody has decided yet are moot; decided ones are history.
  delete from public.requests where requester_id = p_user_id and status = 'pending';

  -- Off every roster, kiosk and app.
  delete from public.profile_locations         where user_id = p_user_id;
  delete from public.person_pins               where person_id = p_user_id;
  delete from public.profile_app_access        where user_id = p_user_id;
  delete from public.profile_feature_overrides where user_id = p_user_id;
  delete from public.staff_ordering_access     where person_id = p_user_id;
  delete from public.invites                   where target_profile_id = p_user_id;
  delete from public.password_resets           where target_profile_id = p_user_id;

  -- Tombstone. Email is cleared so the address can be invited again later
  -- (profiles_email_lower_unique) and a new signup never merges into this row.
  update public.profiles
     set active = false,
         deleted_at = now(),
         email = null
   where id = p_user_id;

  return v_removed;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.is_owner()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists(
    select 1 from public.profiles
    where id = auth.uid() and role = 'owner'
      and offboarded_at is null
      and deleted_at is null
  );
$function$
;

CREATE OR REPLACE FUNCTION public.app_role_rank(p_role text)
 RETURNS integer
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select case p_role
    when 'admin'   then 4
    when 'manager' then 3
    when 'staff'   then 2
    when 'viewer'  then 1
    else 0
  end;
$function$
;

CREATE OR REPLACE FUNCTION public.resolve_app_access_for(p_user_id uuid)
 RETURNS TABLE(app text, app_role text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  with candidates as (
    select pad.app, pad.role as app_role
    from public.profile_positions pp
    join public.position_app_defaults pad on pad.position_id = pp.position_id
    where pp.user_id = p_user_id

    union all

    select m.app, m.app_role
    from public.profiles pr,
         lateral public.map_profile_role_to_app(pr.role) m
    where pr.id = p_user_id
  )
  select distinct on (c.app)
    c.app, c.app_role
  from candidates c
  order by c.app, public.app_role_rank(c.app_role) desc;
$function$
;

CREATE OR REPLACE FUNCTION public.tip_set_flag(p_location uuid, p_period_start date, p_period_end date, p_date date, p_meal text, p_subject text, p_flag text, p_actor uuid, p_actor_name text, p_actor_kind text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_status  text;
  v_json    jsonb;
  v_key     text := to_char(p_date, 'YYYY-MM-DD') || '|' || coalesce(p_meal, '');
  v_subject text := lower(coalesce(p_subject, ''));
  v_new     text := nullif(lower(coalesce(p_flag, '')), '');
  v_old     text;
  v_path    text[];
begin
  if p_meal is null or not public.tip_meal_ok(p_location, p_date, p_meal) then
    return jsonb_build_object('ok', false, 'error', 'bad_meal');
  end if;
  if p_actor_kind is null or p_actor_kind not in ('employee', 'manager') then
    return jsonb_build_object('ok', false, 'error', 'bad_actor');
  end if;
  if v_subject !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return jsonb_build_object('ok', false, 'error', 'bad_subject');
  end if;
  if v_new is not null and v_new not in ('pdr', 'floater', 'bar_direct') then
    return jsonb_build_object('ok', false, 'error', 'bad_flag');
  end if;
  if p_date < p_period_start or p_date > p_period_end then
    return jsonb_build_object('ok', false, 'error', 'bad_date');
  end if;
  -- 0092: no PDR / Floater / Bar Direct on a shift that hasn't happened yet (restaurant
  -- time). Clearing a flag is always allowed.
  if v_new is not null and p_date > (now() at time zone 'America/Los_Angeles')::date then
    return jsonb_build_object('ok', false, 'error', 'future_shift');
  end if;

  insert into public.tip_periods (location_id, period_start, period_end, status, frequency, shifts_json)
  values (p_location, p_period_start, p_period_end, 'open', 'biweekly', '{}'::jsonb)
  on conflict (location_id, period_start) do nothing;

  select status, shifts_json into v_status, v_json
  from public.tip_periods
  where location_id = p_location and period_start = p_period_start
  for update;

  if v_status = 'finalized' then
    return jsonb_build_object('ok', false, 'error', 'period_finalized');
  end if;
  if exists (select 1 from public.location_closed_days where location_id = p_location and closed_date = p_date) then
    return jsonb_build_object('ok', false, 'error', 'day_closed');
  end if;
  if exists (
    select 1 from public.tip_day_approvals
    where location_id = p_location and period_start = p_period_start
      and business_date = p_date and approved_at is not null
  ) then
    return jsonb_build_object('ok', false, 'error', 'day_approved');
  end if;

  v_json := case when jsonb_typeof(v_json) = 'object' then v_json else '{}'::jsonb end;
  v_path := array['shifts', v_key, 'servers', v_subject];
  v_old := v_json #>> (v_path || 'flag'::text);

  if v_old is not distinct from v_new then
    return jsonb_build_object('ok', true, 'changed', false);
  end if;

  if jsonb_typeof(v_json -> 'shifts') is distinct from 'object' then
    v_json := jsonb_set(v_json, '{shifts}', '{}'::jsonb);
  end if;
  if jsonb_typeof(v_json #> array['shifts', v_key]) is distinct from 'object' then
    v_json := jsonb_set(v_json, array['shifts', v_key], '{}'::jsonb);
  end if;
  if jsonb_typeof(v_json #> array['shifts', v_key, 'servers']) is distinct from 'object' then
    v_json := jsonb_set(v_json, array['shifts', v_key, 'servers'], '{}'::jsonb);
  end if;
  if jsonb_typeof(v_json #> array['shifts', v_key, 'bar']) is distinct from 'object' then
    v_json := jsonb_set(v_json, array['shifts', v_key, 'bar'], '{"net":0,"cash":0,"cc":0}'::jsonb);
  end if;
  if jsonb_typeof(v_json #> v_path) is distinct from 'object' then
    v_json := jsonb_set(v_json, v_path, '{"net":0,"cash":0,"cc":0}'::jsonb);
  end if;

  if v_new is null then
    v_json := v_json #- (v_path || 'flag'::text);
  else
    v_json := jsonb_set(v_json, v_path || 'flag'::text, to_jsonb(v_new));
  end if;

  update public.tip_periods
  set shifts_json = v_json, updated_at = now()
  where location_id = p_location and period_start = p_period_start;

  insert into public.tip_input_log
    (location_id, period_start, business_date, meal, subject, field, action,
     old_value, new_value, detail, actor_id, actor_name, actor_kind)
  values
    (p_location, p_period_start, p_date, p_meal, v_subject, 'flag', 'flag',
     null, null, coalesce(v_old, 'none') || ' -> ' || coalesce(v_new, 'none'),
     p_actor, p_actor_name, p_actor_kind);

  return jsonb_build_object('ok', true, 'changed', true);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.kiosk_schedule_day(p_date date)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  with day as (
    select s.id, s.user_id, s.location_id, s.position_id, s.shift_type, s.start_time, s.end_time,
           s.lineup_only, s.planned_user_id, s.planned_location_id, s.special_event_id,
           s.lineup_position_from
      from shifts s
     where s.shift_date = p_date
  )
  select jsonb_build_object(
    'shifts', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', d.id,
               'user_id', d.user_id,
               'location_id', d.location_id,
               'shift_type', d.shift_type,
               'start_time', d.start_time,
               'end_time', d.end_time,
               'lineup_only', coalesce(d.lineup_only, false),
               'planned_user_id', d.planned_user_id,
               'planned_location_id', d.planned_location_id,
               'special_event_id', d.special_event_id,
               'position_from', d.lineup_position_from,
               'position', coalesce(p.name, pp.name, ''),
               'name', nullif(trim(pr.full_name), '')
             ))
        from day d
        left join positions p on p.id = d.position_id
        left join profiles pr on pr.id = d.user_id
        left join lateral (
          select x.name
            from profile_positions pp0
            join positions x on x.id = pp0.position_id
           where pp0.user_id = d.user_id and pp0.is_primary
           limit 1
        ) pp on true
    ), '[]'::jsonb),
    'call_offs', coalesce((
      select jsonb_agg(jsonb_build_object('shift_id', c.shift_id, 'cut_at', c.cut_at))
        from lineup_call_offs c
       where c.shift_id in (select id from day)
    ), '[]'::jsonb),
    'call_ins', coalesce((
      select jsonb_agg(c.shift_id)
        from lineup_call_ins c
       where c.shift_id in (select id from day)
    ), '[]'::jsonb),
    'positions', coalesce((
      select jsonb_agg(jsonb_build_object(
               'location_id', t.location_id,
               'meal', split_part(k.key, '|', 2),
               'user_id', v.key,
               'position', v.value->>'position',
               'from', v.value->>'from'
             ))
        from tip_periods t
        cross join lateral jsonb_each(coalesce(t.shifts_json->'shifts', '{}'::jsonb)) k
        cross join lateral jsonb_each(
          case when jsonb_typeof(k.value->'positions') = 'object' then k.value->'positions' else '{}'::jsonb end
        ) v
       where p_date between t.period_start and t.period_end
         and split_part(k.key, '|', 1) = to_char(p_date, 'YYYY-MM-DD')
         and coalesce(v.value->>'position', '') <> ''
    ), '[]'::jsonb)
  );
$function$
;

CREATE OR REPLACE FUNCTION public.tip_set_person_entry_v2(p_location uuid, p_period_start date, p_period_end date, p_date date, p_meal text, p_subject text, p_net numeric, p_cash numeric, p_sc numeric, p_cc numeric, p_pdr_net numeric, p_pdr_cash numeric, p_pdr_cc numeric, p_pdr_ecf numeric, p_flag text, p_note text, p_actor uuid, p_actor_name text, p_actor_kind text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  r      jsonb;
  fields text[]    := array['net', 'cash', 'sc', 'cc', 'pdr_net', 'pdr_cash', 'pdr_cc', 'pdr_ecf'];
  vals   numeric[] := array[p_net, p_cash, p_sc, p_cc,
                            coalesce(p_pdr_net, 0), coalesce(p_pdr_cash, 0),
                            coalesce(p_pdr_cc, 0), coalesce(p_pdr_ecf, 0)];
  i      int;
begin
  if lower(coalesce(p_subject, '')) !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return jsonb_build_object('ok', false, 'error', 'bad_subject');
  end if;
  if nullif(lower(coalesce(p_flag, '')), '') is not null
     and lower(p_flag) not in ('pdr', 'floater', 'bar_direct') then
    return jsonb_build_object('ok', false, 'error', 'bad_flag');
  end if;

  for i in 1 .. 8 loop
    r := public.tip_set_cell(p_location, p_period_start, p_period_end, p_date, p_meal,
                             p_subject, fields[i], vals[i], p_actor, p_actor_name, p_actor_kind);
    if not coalesce((r ->> 'ok')::boolean, false) then
      if i = 1 then
        return r;
      end if;
      raise exception 'tip_set_person_entry_v2: % failed: %', fields[i], r::text;
    end if;
  end loop;

  r := public.tip_set_flag(p_location, p_period_start, p_period_end, p_date, p_meal,
                           p_subject, p_flag, p_actor, p_actor_name, p_actor_kind);
  if not coalesce((r ->> 'ok')::boolean, false) then
    raise exception 'tip_set_person_entry_v2: flag failed: %', r::text;
  end if;

  insert into public.tip_entry_notes
    (location_id, period_start, business_date, meal, subject, note, updated_by, updated_at)
  values
    (p_location, p_period_start, p_date, p_meal, lower(p_subject),
     left(coalesce(p_note, ''), 500), p_actor, now())
  on conflict (location_id, period_start, business_date, meal, subject)
  do update set note = excluded.note, updated_by = excluded.updated_by, updated_at = now();

  return jsonb_build_object('ok', true);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.tip_set_person_entry_v3(p_location uuid, p_period_start date, p_period_end date, p_date date, p_meal text, p_subject text, p_net numeric, p_cash numeric, p_sc numeric, p_cc numeric, p_pdr_net numeric, p_pdr_cash numeric, p_pdr_cc numeric, p_pdr_ecf numeric, p_pdr_sc numeric, p_flag text, p_note text, p_actor uuid, p_actor_name text, p_actor_kind text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  r      jsonb;
  fields text[]    := array['net', 'cash', 'sc', 'cc', 'pdr_net', 'pdr_cash', 'pdr_sc', 'pdr_cc', 'pdr_ecf'];
  vals   numeric[] := array[p_net, p_cash, p_sc, p_cc,
                            coalesce(p_pdr_net, 0), coalesce(p_pdr_cash, 0), coalesce(p_pdr_sc, 0),
                            coalesce(p_pdr_cc, 0), coalesce(p_pdr_ecf, 0)];
  i      int;
begin
  if lower(coalesce(p_subject, '')) !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return jsonb_build_object('ok', false, 'error', 'bad_subject');
  end if;
  if nullif(lower(coalesce(p_flag, '')), '') is not null
     and lower(p_flag) not in ('pdr', 'floater', 'bar_direct') then
    return jsonb_build_object('ok', false, 'error', 'bad_flag');
  end if;

  for i in 1 .. 9 loop
    r := public.tip_set_cell(p_location, p_period_start, p_period_end, p_date, p_meal,
                             p_subject, fields[i], vals[i], p_actor, p_actor_name, p_actor_kind);
    if not coalesce((r ->> 'ok')::boolean, false) then
      if i = 1 then
        return r;
      end if;
      raise exception 'tip_set_person_entry_v3: % failed: %', fields[i], r::text;
    end if;
  end loop;

  r := public.tip_set_flag(p_location, p_period_start, p_period_end, p_date, p_meal,
                           p_subject, p_flag, p_actor, p_actor_name, p_actor_kind);
  if not coalesce((r ->> 'ok')::boolean, false) then
    raise exception 'tip_set_person_entry_v3: flag failed: %', r::text;
  end if;

  insert into public.tip_entry_notes
    (location_id, period_start, business_date, meal, subject, note, updated_by, updated_at)
  values
    (p_location, p_period_start, p_date, p_meal, lower(p_subject),
     left(coalesce(p_note, ''), 500), p_actor, now())
  on conflict (location_id, period_start, business_date, meal, subject)
  do update set note = excluded.note, updated_by = excluded.updated_by, updated_at = now();

  return jsonb_build_object('ok', true);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.map_profile_role_to_app(p_role text)
 RETURNS TABLE(app text, app_role text)
 LANGUAGE plpgsql
 IMMUTABLE
AS $function$
begin
  if p_role = 'owner' then
    return query values
      ('SCHEDULING'::text, 'admin'::text),
      ('BEVERAGE'::text,   'admin'::text),
      ('TIPS'::text,       'admin'::text);
  elsif p_role = 'manager' then
    return query values
      ('SCHEDULING'::text, 'manager'::text),
      ('BEVERAGE'::text,   'manager'::text),
      ('TIPS'::text,       'manager'::text);
  elsif p_role = 'supervisor' then
    return query values
      ('SCHEDULING'::text, 'manager'::text),
      ('BEVERAGE'::text,   'viewer'::text),
      ('TIPS'::text,       'manager'::text);
  elsif p_role = 'staff' then
    return query values
      ('SCHEDULING'::text, 'staff'::text),
      ('TIPS'::text,       'staff'::text);
  end if;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.duty_touch_updated()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  new.updated_at := now();
  return new;
end $function$
;

CREATE OR REPLACE FUNCTION public.duty_reorder_tasks(p_list_id uuid, p_task_ids uuid[])
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  update public.duty_tasks t
     set sort_order = o.rn
    from (
      select id, row_number() over (
               order by coalesce(array_position(p_task_ids, id), 1000000), sort_order, created_at) as rn
        from public.duty_tasks
       where list_id = p_list_id and archived_at is null
    ) o
   where t.id = o.id and t.sort_order is distinct from o.rn;
end $function$
;

CREATE OR REPLACE FUNCTION public.duty_move_task(p_task_id uuid, p_to_list uuid, p_to_order uuid[], p_from_order uuid[])
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_from uuid;
  v_from_loc uuid;
  v_to_loc uuid;
begin
  select t.list_id, l.location_id into v_from, v_from_loc
    from public.duty_tasks t join public.duty_lists l on l.id = t.list_id
   where t.id = p_task_id
   for update of t;
  if v_from is null then raise exception 'duty_move_task: task not found'; end if;
  select location_id into v_to_loc from public.duty_lists where id = p_to_list and archived_at is null;
  if v_to_loc is null or v_to_loc <> v_from_loc then
    raise exception 'duty_move_task: target list not found at this location';
  end if;
  update public.duty_tasks set list_id = p_to_list where id = p_task_id;
  perform public.duty_reorder_tasks(p_to_list, p_to_order);
  if v_from <> p_to_list then
    perform public.duty_reorder_tasks(v_from, p_from_order);
  end if;
end $function$
;

CREATE OR REPLACE FUNCTION public.clock_fix_before_update()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if current_setting('sophra.profile_merge', true) = 'on' then
    return new;
  end if;
  if new.id <> old.id
     or new.person_id is distinct from old.person_id and new.person_id is not null
     or new.location_id is distinct from old.location_id and new.location_id is not null
     or new.person_name <> old.person_name
     or new.shift_date <> old.shift_date
     or new.issue <> old.issue
     or new.gusto_time is distinct from old.gusto_time
     or new.correct_time is distinct from old.correct_time
     or new.explanation <> old.explanation
     or new.confirmed <> old.confirmed
     or new.created_at <> old.created_at then
    raise exception 'clock_fix_requests: only the status and note can change';
  end if;
  new.resolved_by := old.resolved_by;
  new.resolved_by_name := old.resolved_by_name;
  new.resolved_at := old.resolved_at;
  if new.status is distinct from old.status then
    if new.status = 'pending' then
      new.resolved_by := null;
      new.resolved_by_name := null;
      new.resolved_at := null;
      new.manager_note := null;
    else
      new.resolved_by := auth.uid();
      new.resolved_by_name := (select nullif(btrim(full_name), '') from public.profiles where id = auth.uid());
      new.resolved_at := now();
    end if;
  end if;
  if new.status <> 'not_fixed' then
    new.manager_note := null;
  end if;
  new.updated_at := now();
  return new;
end $function$
;

CREATE OR REPLACE FUNCTION public.tip_meal_ok(p_location uuid, p_date date, p_meal text)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  select case
    when p_meal in ('Lunch', 'Dinner') then true
    when p_meal ~ '^event:[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
      exists (
        select 1 from public.special_events e
        where e.id = (substr(p_meal, 7))::uuid
          and e.location_id = p_location
          and e.event_date = p_date
      )
    else false
  end;
$function$
;

CREATE OR REPLACE FUNCTION public.close_day_remove_shifts(p_location uuid, p_date date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_res     jsonb;
  v_removed int;
begin
  v_res := public.set_day_closed(p_location, p_date, true);
  if not coalesce((v_res ->> 'ok')::boolean, false) then
    return v_res;
  end if;

  perform 1 from public.shifts
  where location_id = p_location and shift_date = p_date
  for update;

  insert into public.closed_day_removed_shifts (location_id, closed_date, shift_id, shift, removed_by)
  select p_location, p_date, s.id, to_jsonb(s), auth.uid()
  from public.shifts s
  where s.location_id = p_location and s.shift_date = p_date;

  delete from public.shifts
  where location_id = p_location and shift_date = p_date;
  get diagnostics v_removed = row_count;

  return jsonb_build_object('ok', true, 'removed', v_removed);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.reopen_day(p_location uuid, p_date date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_res     jsonb;
  v_pending int;
begin
  v_res := public.set_day_closed(p_location, p_date, false);
  if not coalesce((v_res ->> 'ok')::boolean, false) then
    return v_res;
  end if;

  select count(*) into v_pending
  from public.closed_day_removed_shifts
  where location_id = p_location and closed_date = p_date and outcome is null;

  return jsonb_build_object('ok', true, 'pending', v_pending);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.sync_profile_app_access_from_profile_role()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  actor uuid;
begin
  if new.role is not distinct from old.role then
    return new;
  end if;
  if new.offboarded_at is not null then
    return new;
  end if;

  begin
    actor := auth.uid();
  exception when others then
    actor := null;
  end;

  insert into public.profile_app_access (user_id, app, role, granted_at, granted_by)
  select new.id, r.app, r.app_role, now(), actor
  from public.resolve_app_access_for(new.id) r
  on conflict (user_id, app) do update
    set role       = excluded.role,
        granted_at = excluded.granted_at,
        granted_by = excluded.granted_by;

  delete from public.profile_app_access paa
  where paa.user_id = new.id
    and paa.app not in (select app from public.resolve_app_access_for(new.id));

  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.offboard_guard(p_user_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_caller_role text;
  v_target_role text;
begin
  if auth.uid() is null then
    raise exception 'Not signed in.';
  end if;
  if not public.is_manager() then
    raise exception 'Only a manager can remove or restore a team member.';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'You can''t remove yourself.';
  end if;
  select role into v_caller_role from public.profiles where id = auth.uid();
  select role into v_target_role from public.profiles where id = p_user_id;
  if v_target_role is null then
    raise exception 'That team member doesn''t exist.';
  end if;
  if v_target_role = 'owner' and v_caller_role <> 'owner' then
    raise exception 'Only an owner can remove or restore an owner.';
  end if;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.offboard_preview(p_user_id uuid, p_last_day date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_today date := (now() at time zone 'America/Los_Angeles')::date;
begin
  perform public.offboard_guard(p_user_id);
  if p_last_day is null then
    raise exception 'Pick a last working day.';
  end if;

  return jsonb_build_object(
    'today', v_today,
    'shifts', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', s.id,
               'date', s.shift_date,
               'start', s.start_time,
               'end', s.end_time,
               'location', l.name,
               'position', p.name,
               'shift_type', s.shift_type,
               'published', s.published,
               'already_happened', s.shift_date <= v_today
             ) order by s.shift_date, s.start_time)
        from public.shifts s
        left join public.locations l on l.id = s.location_id
        left join public.positions p on p.id = s.position_id
       where s.user_id = p_user_id and s.shift_date > p_last_day
    ), '[]'::jsonb),
    'template_slots', (select count(*) from public.schedule_template_shifts where user_id = p_user_id)
  );
end;
$function$
;

CREATE OR REPLACE FUNCTION public.offboard_team_member(p_user_id uuid, p_last_day date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_today       date := (now() at time zone 'America/Los_Angeles')::date;
  v_profile     public.profiles;
  v_actor_name  text;
  v_snap_id     bigint;
  v_shifts      jsonb;
  v_requests    jsonb;
  v_slots       jsonb;
  v_planned     jsonb;
  v_removed     integer;
begin
  perform public.offboard_guard(p_user_id);
  if p_last_day is null then
    raise exception 'Pick a last working day.';
  end if;
  if p_last_day > v_today then
    raise exception 'The last working day can''t be in the future. Remove them on (or after) their last day.';
  end if;

  select * into v_profile from public.profiles where id = p_user_id for update;
  if v_profile.offboarded_at is not null or v_profile.deleted_at is not null then
    raise exception '% is already removed from the team.', coalesce(v_profile.full_name, 'This person');
  end if;

  select full_name into v_actor_name from public.profiles where id = auth.uid();

  select coalesce(jsonb_agg(to_jsonb(s) order by s.shift_date), '[]'::jsonb)
    into v_shifts
    from public.shifts s
   where s.user_id = p_user_id and s.shift_date > p_last_day;

  select coalesce(jsonb_agg(to_jsonb(r)), '[]'::jsonb)
    into v_requests
    from public.requests r
   where r.shift_id in (select id from public.shifts where user_id = p_user_id and shift_date > p_last_day);

  select coalesce(jsonb_agg(id), '[]'::jsonb)
    into v_slots
    from public.schedule_template_shifts where user_id = p_user_id;

  select coalesce(jsonb_agg(id), '[]'::jsonb)
    into v_planned
    from public.shifts
   where planned_user_id = p_user_id and shift_date > p_last_day;

  insert into public.profile_offboard_snapshots (
    user_id, offboarded_by, last_working_day,
    app_access, feature_overrides, ordering_access, pin_access_enabled,
    removed_shifts, linked_requests, template_slot_ids, planned_shift_ids
  ) values (
    p_user_id, auth.uid(), p_last_day,
    coalesce((select jsonb_agg(to_jsonb(a)) from public.profile_app_access a where a.user_id = p_user_id), '[]'::jsonb),
    coalesce((select jsonb_agg(to_jsonb(f)) from public.profile_feature_overrides f where f.user_id = p_user_id), '[]'::jsonb),
    coalesce((select jsonb_agg(to_jsonb(o)) from public.staff_ordering_access o where o.person_id = p_user_id), '[]'::jsonb),
    (select access_enabled from public.person_pins where person_id = p_user_id),
    v_shifts, v_requests, v_slots, v_planned
  ) returning id into v_snap_id;

  delete from public.shifts where user_id = p_user_id and shift_date > p_last_day;
  get diagnostics v_removed = row_count;

  update public.shifts set planned_user_id = null
   where planned_user_id = p_user_id and shift_date > p_last_day;

  update public.schedule_template_shifts set user_id = null where user_id = p_user_id;

  delete from public.profile_app_access        where user_id = p_user_id;
  delete from public.profile_feature_overrides where user_id = p_user_id;
  delete from public.staff_ordering_access     where person_id = p_user_id;

  update public.person_pins
     set offboarded_at = now(), access_enabled = false, updated_at = now()
   where person_id = p_user_id;
  insert into public.person_pin_log (person_id, action, actor_id, actor_name)
  values (p_user_id, 'offboarded', auth.uid(), nullif(btrim(coalesce(v_actor_name, '')), ''));

  update public.invites set expires_at = now()
   where target_profile_id = p_user_id and used_at is null and expires_at > now();
  update public.password_resets set expires_at = now()
   where target_profile_id = p_user_id and used_at is null and expires_at > now();

  update public.profiles
     set active = false,
         offboarded_at = now(),
         offboarded_by = auth.uid(),
         last_working_day = p_last_day
   where id = p_user_id;

  return jsonb_build_object('ok', true, 'removed_shifts', v_removed, 'snapshot_id', v_snap_id);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.delete_team_member_permanently(p_user_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_name text;
begin
  perform public.offboard_guard(p_user_id);
  select full_name into v_name from public.profiles where id = p_user_id for update;
  if public.profile_has_history(p_user_id) then
    raise exception '% has shifts, requests, tips or other history and can''t be permanently deleted. Use Remove from team instead.', coalesce(v_name, 'This person');
  end if;
  delete from public.profiles where id = p_user_id;
  return jsonb_build_object('ok', true);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.restore_team_member(p_user_id uuid, p_restore_shifts boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_today      date := (now() at time zone 'America/Los_Angeles')::date;
  v_profile    public.profiles;
  v_snap       public.profile_offboard_snapshots;
  v_actor_name text;
  v_shifts     integer := 0;
  v_slots      integer := 0;
begin
  perform public.offboard_guard(p_user_id);

  select * into v_profile from public.profiles where id = p_user_id for update;
  if v_profile.offboarded_at is null and v_profile.deleted_at is null then
    raise exception '% is already on the team.', coalesce(v_profile.full_name, 'This person');
  end if;

  select full_name into v_actor_name from public.profiles where id = auth.uid();

  select * into v_snap from public.profile_offboard_snapshots
   where user_id = p_user_id and restored_at is null
   order by offboarded_at desc limit 1;

  update public.profiles
     set active = true,
         offboarded_at = null,
         offboarded_by = null,
         last_working_day = null,
         deleted_at = null
   where id = p_user_id;

  if v_snap.id is not null then
    insert into public.profile_app_access
      select * from jsonb_populate_recordset(null::public.profile_app_access, v_snap.app_access)
    on conflict do nothing;
    insert into public.profile_feature_overrides
      select * from jsonb_populate_recordset(null::public.profile_feature_overrides, v_snap.feature_overrides)
    on conflict do nothing;
    insert into public.staff_ordering_access
      select * from jsonb_populate_recordset(null::public.staff_ordering_access, v_snap.ordering_access)
    on conflict do nothing;

    if p_restore_shifts then
      insert into public.shifts
        select s.* from jsonb_populate_recordset(null::public.shifts, v_snap.removed_shifts) s
         where s.shift_date >= v_today
           and not exists (select 1 from public.location_closed_days c
                            where c.location_id = s.location_id and c.closed_date = s.shift_date)
      on conflict (id) do nothing;
      get diagnostics v_shifts = row_count;

      update public.schedule_template_shifts set user_id = p_user_id
       where user_id is null
         and id in (select (jsonb_array_elements_text(v_snap.template_slot_ids))::uuid);
      get diagnostics v_slots = row_count;
    end if;

    update public.profile_offboard_snapshots
       set restored_at = now(), restored_by = auth.uid(),
           shifts_restored = case when p_restore_shifts then v_shifts else 0 end
     where id = v_snap.id;
  end if;

  update public.person_pins
     set offboarded_at = null,
         access_enabled = coalesce(v_snap.pin_access_enabled, access_enabled),
         pin_hash = null, pin_set_at = null,
         reset_by = auth.uid(), reset_at = now(), updated_at = now()
   where person_id = p_user_id;
  insert into public.person_pin_log (person_id, action, actor_id, actor_name)
  values (p_user_id, 'restored', auth.uid(), nullif(btrim(coalesce(v_actor_name, '')), ''));

  return jsonb_build_object(
    'ok', true,
    'had_snapshot', v_snap.id is not null,
    'shifts_restored', v_shifts,
    'template_slots_restored', v_slots,
    'needs_invite', v_profile.email is null
  );
end;
$function$
;

CREATE OR REPLACE FUNCTION public.profile_has_history(p_user_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select exists (select 1 from public.shifts where user_id = p_user_id or planned_user_id = p_user_id)
      or exists (select 1 from public.requests where requester_id = p_user_id or target_user_id = p_user_id or prev_user_id = p_user_id)
      or exists (select 1 from public.tip_period_adjustments where user_id = p_user_id)
      or exists (select 1 from public.staff_compensation where user_id = p_user_id)
      or exists (select 1 from public.clock_fix_requests where person_id = p_user_id)
      or exists (select 1 from public.duty_signoffs where completed_by = p_user_id)
      or exists (select 1 from public.person_pin_log where person_id = p_user_id)
      or exists (select 1 from public.staff_ordering_access_log where person_id = p_user_id)
      or exists (select 1 from public.profile_offboard_snapshots where user_id = p_user_id);
$function$
;

CREATE OR REPLACE FUNCTION public.tip_set_cell(p_location uuid, p_period_start date, p_period_end date, p_date date, p_meal text, p_subject text, p_field text, p_value numeric, p_actor uuid, p_actor_name text, p_actor_kind text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_status   text;
  v_json     jsonb;
  v_key      text := to_char(p_date, 'YYYY-MM-DD') || '|' || coalesce(p_meal, '');
  v_subject  text := lower(coalesce(p_subject, ''));
  v_is_pdr   boolean := p_field like 'pdr\_%';
  v_leaf     text := case when p_field like 'pdr\_%' then substr(p_field, 5) else p_field end;
  v_path     text[];
  v_old      numeric;
  v_new      numeric;
  v_has_prov boolean;
  v_changed  boolean;
begin
  if p_field is null
     or p_field not in ('net', 'cash', 'sc', 'cc', 'pdr_net', 'pdr_cash', 'pdr_sc', 'pdr_cc', 'pdr_ecf') then
    return jsonb_build_object('ok', false, 'error', 'bad_field');
  end if;
  if p_meal is null or not public.tip_meal_ok(p_location, p_date, p_meal)
     or (p_meal like 'event:%' and ((p_field in ('cash', 'pdr_net', 'pdr_cash', 'pdr_sc', 'pdr_cc', 'pdr_ecf') and coalesce(p_value, 0) <> 0)
                                   or lower(coalesce(p_subject, '')) in ('buyout', 'pdr'))) then
    return jsonb_build_object('ok', false, 'error', 'bad_meal');
  end if;
  if p_actor_kind is null or p_actor_kind not in ('employee', 'manager') then
    return jsonb_build_object('ok', false, 'error', 'bad_actor');
  end if;
  if p_value is null or p_value < 0 or p_value >= 10000000 then
    return jsonb_build_object('ok', false, 'error', 'bad_value');
  end if;
  if v_subject not in ('bar', 'pdr', 'buyout')
     and v_subject !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return jsonb_build_object('ok', false, 'error', 'bad_subject');
  end if;
  if v_is_pdr and v_subject in ('bar', 'pdr', 'buyout') then
    return jsonb_build_object('ok', false, 'error', 'bad_subject');
  end if;
  if p_date < p_period_start or p_date > p_period_end then
    return jsonb_build_object('ok', false, 'error', 'bad_date');
  end if;
  v_new := round(p_value, 2);

  insert into public.tip_periods (location_id, period_start, period_end, status, frequency, shifts_json)
  values (p_location, p_period_start, p_period_end, 'open', 'biweekly', '{}'::jsonb)
  on conflict (location_id, period_start) do nothing;

  select status, shifts_json into v_status, v_json
  from public.tip_periods
  where location_id = p_location and period_start = p_period_start
  for update;

  if v_status = 'finalized' then
    return jsonb_build_object('ok', false, 'error', 'period_finalized');
  end if;
  if exists (
    select 1 from public.location_closed_days
    where location_id = p_location and closed_date = p_date
  ) then
    return jsonb_build_object('ok', false, 'error', 'day_closed');
  end if;
  if exists (
    select 1 from public.tip_day_approvals
    where location_id = p_location and period_start = p_period_start
      and business_date = p_date and approved_at is not null
  ) then
    return jsonb_build_object('ok', false, 'error', 'day_approved');
  end if;

  v_json := case when jsonb_typeof(v_json) = 'object' then v_json else '{}'::jsonb end;

  if v_subject = 'buyout' then
    v_path := array['buyoutMoney', v_key];
  elsif v_subject in ('bar', 'pdr') then
    v_path := array['shifts', v_key, v_subject];
  elsif v_is_pdr then
    v_path := array['shifts', v_key, 'servers', v_subject, 'pdr'];
  else
    v_path := array['shifts', v_key, 'servers', v_subject];
  end if;

  v_old := nullif(v_json #>> (v_path || v_leaf), '')::numeric;

  if v_is_pdr and v_old is null and v_new = 0 then
    return jsonb_build_object('ok', true, 'old', null, 'new', v_new, 'changed', false);
  end if;

  select exists (
    select 1 from public.tip_input_audit
    where location_id = p_location and period_start = p_period_start
      and business_date = p_date and meal = p_meal
      and subject = v_subject and field = p_field
  ) into v_has_prov;

  v_changed := v_old is distinct from v_new;
  if not v_changed and v_has_prov then
    return jsonb_build_object('ok', true, 'old', v_old, 'new', v_new, 'changed', false);
  end if;

  if v_subject = 'buyout' then
    if jsonb_typeof(v_json -> 'buyoutMoney') is distinct from 'object' then
      v_json := jsonb_set(v_json, '{buyoutMoney}', '{}'::jsonb);
    end if;
  else
    if jsonb_typeof(v_json -> 'shifts') is distinct from 'object' then
      v_json := jsonb_set(v_json, '{shifts}', '{}'::jsonb);
    end if;
    if jsonb_typeof(v_json #> array['shifts', v_key]) is distinct from 'object' then
      v_json := jsonb_set(v_json, array['shifts', v_key], '{}'::jsonb);
    end if;
    if jsonb_typeof(v_json #> array['shifts', v_key, 'servers']) is distinct from 'object' then
      v_json := jsonb_set(v_json, array['shifts', v_key, 'servers'], '{}'::jsonb);
    end if;
    if jsonb_typeof(v_json #> array['shifts', v_key, 'bar']) is distinct from 'object' then
      v_json := jsonb_set(v_json, array['shifts', v_key, 'bar'], '{"net":0,"cash":0,"cc":0}'::jsonb);
    end if;
    if v_is_pdr
       and jsonb_typeof(v_json #> array['shifts', v_key, 'servers', v_subject]) is distinct from 'object' then
      v_json := jsonb_set(v_json, array['shifts', v_key, 'servers', v_subject], '{"net":0,"cash":0,"cc":0}'::jsonb);
    end if;
  end if;
  if jsonb_typeof(v_json #> v_path) is distinct from 'object' then
    v_json := jsonb_set(
      v_json, v_path,
      case when v_is_pdr then '{"net":0,"cash":0,"cc":0,"ecf":0}'::jsonb
           else '{"net":0,"cash":0,"cc":0}'::jsonb end);
  end if;
  v_json := jsonb_set(v_json, v_path || v_leaf, to_jsonb(v_new));

  update public.tip_periods
  set shifts_json = v_json, updated_at = now()
  where location_id = p_location and period_start = p_period_start;

  insert into public.tip_input_audit as a
    (location_id, period_start, business_date, meal, subject, field,
     entered_by, entered_at, updated_by, updated_at)
  values
    (p_location, p_period_start, p_date, p_meal, v_subject, p_field,
     case when coalesce(v_old, 0) = 0 then p_actor end,
     case when coalesce(v_old, 0) = 0 then now() end,
     case when coalesce(v_old, 0) = 0 then null else p_actor end,
     case when coalesce(v_old, 0) = 0 then null else now() end)
  on conflict (location_id, period_start, business_date, meal, subject, field)
  do update set updated_by = p_actor, updated_at = now();

  insert into public.tip_input_log
    (location_id, period_start, business_date, meal, subject, field, action,
     old_value, new_value, actor_id, actor_name, actor_kind)
  values
    (p_location, p_period_start, p_date, p_meal, v_subject, p_field,
     case when p_actor_kind = 'manager' and coalesce(v_old, 0) <> 0 then 'correction' else 'entry' end,
     v_old, v_new, p_actor, p_actor_name, p_actor_kind);

  return jsonb_build_object('ok', true, 'old', v_old, 'new', v_new, 'changed', true);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.tip_set_day_approval(p_location uuid, p_period_start date, p_period_end date, p_date date, p_action text, p_toast numeric, p_actor uuid, p_actor_name text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_status   text;
  v_row      public.tip_day_approvals;
  v_old_toast numeric;
  v_new_toast numeric;
begin
  if p_action is null or p_action not in ('approve', 'reopen', 'toast') then
    return jsonb_build_object('ok', false, 'error', 'bad_action');
  end if;
  if p_date < p_period_start or p_date > p_period_end then
    return jsonb_build_object('ok', false, 'error', 'bad_date');
  end if;
  if p_toast is not null and (p_toast < 0 or p_toast >= 100000000) then
    return jsonb_build_object('ok', false, 'error', 'bad_value');
  end if;

  insert into public.tip_periods (location_id, period_start, period_end, status, frequency, shifts_json)
  values (p_location, p_period_start, p_period_end, 'open', 'biweekly', '{}'::jsonb)
  on conflict (location_id, period_start) do nothing;

  select status into v_status
  from public.tip_periods
  where location_id = p_location and period_start = p_period_start
  for update;
  if v_status = 'finalized' then
    return jsonb_build_object('ok', false, 'error', 'period_finalized');
  end if;
  if p_action in ('approve', 'toast') and exists (
    select 1 from public.location_closed_days
    where location_id = p_location and closed_date = p_date
  ) then
    return jsonb_build_object('ok', false, 'error', 'day_closed');
  end if;

  select * into v_row from public.tip_day_approvals
  where location_id = p_location and period_start = p_period_start and business_date = p_date;
  v_old_toast := v_row.toast_net_sale;

  if p_action = 'toast' then
    if v_row.approved_at is not null then
      return jsonb_build_object('ok', false, 'error', 'day_approved');
    end if;
    v_new_toast := round(p_toast, 2);
    if v_old_toast is not distinct from v_new_toast then
      return jsonb_build_object('ok', true, 'changed', false);
    end if;
    insert into public.tip_day_approvals (location_id, period_start, business_date, toast_net_sale)
    values (p_location, p_period_start, p_date, v_new_toast)
    on conflict (location_id, period_start, business_date)
    do update set toast_net_sale = v_new_toast, updated_at = now();
    insert into public.tip_input_log
      (location_id, period_start, business_date, action, old_value, new_value,
       actor_id, actor_name, actor_kind)
    values (p_location, p_period_start, p_date, 'toast', v_old_toast, v_new_toast,
            p_actor, p_actor_name, 'manager');

  elsif p_action = 'approve' then
    if v_row.approved_at is not null then
      return jsonb_build_object('ok', true, 'changed', false);
    end if;
    v_new_toast := coalesce(round(p_toast, 2), v_old_toast);
    insert into public.tip_day_approvals
      (location_id, period_start, business_date, toast_net_sale, approved_by, approved_at)
    values (p_location, p_period_start, p_date, v_new_toast, p_actor, now())
    on conflict (location_id, period_start, business_date)
    do update set toast_net_sale = v_new_toast, approved_by = p_actor,
                  approved_at = now(), updated_at = now();
    insert into public.tip_input_log
      (location_id, period_start, business_date, action, old_value, new_value,
       actor_id, actor_name, actor_kind)
    values (p_location, p_period_start, p_date, 'approve', v_old_toast, v_new_toast,
            p_actor, p_actor_name, 'manager');

  else
    if v_row.approved_at is null then
      return jsonb_build_object('ok', true, 'changed', false);
    end if;
    update public.tip_day_approvals
    set approved_by = null, approved_at = null, updated_at = now()
    where location_id = p_location and period_start = p_period_start and business_date = p_date;
    insert into public.tip_input_log
      (location_id, period_start, business_date, action, old_value, new_value,
       actor_id, actor_name, actor_kind)
    values (p_location, p_period_start, p_date, 'reopen', v_old_toast, v_old_toast,
            p_actor, p_actor_name, 'manager');
  end if;

  return jsonb_build_object('ok', true, 'changed', true);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.profiles_offboard_auth_lock()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if old.offboarded_at is null and new.offboarded_at is not null then
    update auth.users
       set banned_until = now() + interval '100 years', updated_at = now()
     where id = new.id;
    delete from auth.refresh_tokens where user_id = new.id::text;
    delete from auth.sessions where user_id = new.id;
  elsif old.offboarded_at is not null and new.offboarded_at is null then
    update auth.users
       set banned_until = null, updated_at = now()
     where id = new.id;
  end if;
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.set_day_closed(p_location uuid, p_date date, p_closed boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_period  public.tip_periods;
  v_found   boolean;
  v_key     text;
  v_has     boolean := false;
  v_rows    int;
begin
  if not public.is_manager() then
    return jsonb_build_object('ok', false, 'error', 'forbidden');
  end if;

  select * into v_period from public.tip_periods
  where location_id = p_location and p_date between period_start and period_end
  order by period_start desc limit 1
  for update;
  v_found := found;

  if v_found and v_period.status = 'finalized' then
    return jsonb_build_object('ok', false, 'error', 'period_finalized');
  end if;

  if p_closed and v_found then
    if exists (
      select 1 from public.tip_day_approvals
      where location_id = p_location and period_start = v_period.period_start
        and business_date = p_date and approved_at is not null
    ) then
      return jsonb_build_object('ok', false, 'error', 'day_approved');
    end if;

    foreach v_key in array array[to_char(p_date, 'YYYY-MM-DD') || '|Lunch',
                                 to_char(p_date, 'YYYY-MM-DD') || '|Dinner'] loop
      select exists (
        select 1 from (
          select f.val
            from jsonb_each(case when jsonb_typeof(v_period.shifts_json #> array['shifts', v_key, 'servers']) = 'object'
                                 then v_period.shifts_json #> array['shifts', v_key, 'servers'] else '{}'::jsonb end) s(uid, money),
                 jsonb_each_text(case when jsonb_typeof(s.money) = 'object' then s.money else '{}'::jsonb end) f(field, val)
          union all
          select f.val from jsonb_each_text(case when jsonb_typeof(v_period.shifts_json #> array['shifts', v_key, 'bar']) = 'object'
                                                 then v_period.shifts_json #> array['shifts', v_key, 'bar'] else '{}'::jsonb end) f(field, val)
          union all
          select f.val from jsonb_each_text(case when jsonb_typeof(v_period.shifts_json #> array['shifts', v_key, 'pdr']) = 'object'
                                                 then v_period.shifts_json #> array['shifts', v_key, 'pdr'] else '{}'::jsonb end) f(field, val)
          union all
          select f.val from jsonb_each_text(case when jsonb_typeof(v_period.shifts_json #> array['buyoutMoney', v_key]) = 'object'
                                                 then v_period.shifts_json #> array['buyoutMoney', v_key] else '{}'::jsonb end) f(field, val)
        ) x
        where x.val ~ '^[0-9]+(\.[0-9]+)?$' and x.val::numeric > 0
      ) into v_has;
      if v_has then
        return jsonb_build_object('ok', false, 'error', 'has_tip_entries');
      end if;
    end loop;
  end if;

  if p_closed then
    insert into public.location_closed_days (location_id, closed_date, closed_by)
    values (p_location, p_date, auth.uid())
    on conflict (location_id, closed_date) do nothing;
  else
    delete from public.location_closed_days
    where location_id = p_location and closed_date = p_date;
  end if;
  get diagnostics v_rows = row_count;

  return jsonb_build_object('ok', true, 'changed', v_rows > 0);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.shifts_block_removed_staff()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_last date;
  v_off  timestamptz;
  v_del  timestamptz;
  v_name text;
begin
  if new.user_id is null then
    return new;
  end if;
  if tg_op = 'UPDATE'
     and new.user_id is not distinct from old.user_id
     and new.shift_date is not distinct from old.shift_date then
    return new;
  end if;

  select last_working_day, offboarded_at, deleted_at, full_name
    into v_last, v_off, v_del, v_name
    from public.profiles where id = new.user_id;
  if v_off is null and v_del is null then
    return new;
  end if;

  v_last := coalesce(v_last, (coalesce(v_off, v_del) at time zone 'America/Los_Angeles')::date);
  if new.shift_date > v_last then
    raise exception '% was removed from the team (last working day %). They can''t be scheduled after that.',
      coalesce(v_name, 'This person'), to_char(v_last, 'Dy Mon FMDD');
  end if;
  return new;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.tip_set_position(p_location uuid, p_period_start date, p_period_end date, p_date date, p_meal text, p_subject text, p_position text, p_from text, p_actor uuid, p_actor_name text, p_actor_kind text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_status  text; v_json jsonb;
  v_key     text := to_char(p_date, 'YYYY-MM-DD') || '|' || coalesce(p_meal, '');
  v_subject text := lower(coalesce(p_subject, ''));
  v_new     text; v_old text; v_from text; v_path text[];
begin
  if p_meal is null or not public.tip_meal_ok(p_location, p_date, p_meal) then return jsonb_build_object('ok', false, 'error', 'bad_meal'); end if;
  if p_actor_kind is null or p_actor_kind not in ('employee', 'manager') then return jsonb_build_object('ok', false, 'error', 'bad_actor'); end if;
  if v_subject !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then return jsonb_build_object('ok', false, 'error', 'bad_subject'); end if;
  if p_date < p_period_start or p_date > p_period_end then return jsonb_build_object('ok', false, 'error', 'bad_date'); end if;
  if nullif(btrim(coalesce(p_position, '')), '') is not null then
    select name into v_new from public.positions where lower(name) = lower(btrim(p_position)) limit 1;
    if v_new is null then return jsonb_build_object('ok', false, 'error', 'bad_position'); end if;
  end if;
  insert into public.tip_periods (location_id, period_start, period_end, status, frequency, shifts_json)
  values (p_location, p_period_start, p_period_end, 'open', 'biweekly', '{}'::jsonb)
  on conflict (location_id, period_start) do nothing;
  select status, shifts_json into v_status, v_json from public.tip_periods
  where location_id = p_location and period_start = p_period_start for update;
  if v_status = 'finalized' then return jsonb_build_object('ok', false, 'error', 'period_finalized'); end if;
  if exists (select 1 from public.location_closed_days where location_id = p_location and closed_date = p_date) then
    return jsonb_build_object('ok', false, 'error', 'day_closed'); end if;
  if exists (select 1 from public.tip_day_approvals where location_id = p_location and period_start = p_period_start and business_date = p_date and approved_at is not null) then
    return jsonb_build_object('ok', false, 'error', 'day_approved'); end if;
  v_json := case when jsonb_typeof(v_json) = 'object' then v_json else '{}'::jsonb end;
  v_path := array['shifts', v_key, 'positions', v_subject];
  v_old  := v_json #>> (v_path || 'position'::text);
  v_from := coalesce(v_json #>> (v_path || 'from'::text), nullif(btrim(coalesce(p_from, '')), ''));
  if v_new is not null and v_from is not null and lower(v_new) = lower(v_from) then v_new := null; end if;
  if v_old is not distinct from v_new then return jsonb_build_object('ok', true, 'changed', false); end if;
  if jsonb_typeof(v_json -> 'shifts') is distinct from 'object' then v_json := jsonb_set(v_json, '{shifts}', '{}'::jsonb); end if;
  if jsonb_typeof(v_json #> array['shifts', v_key]) is distinct from 'object' then v_json := jsonb_set(v_json, array['shifts', v_key], '{}'::jsonb); end if;
  if jsonb_typeof(v_json #> array['shifts', v_key, 'servers']) is distinct from 'object' then v_json := jsonb_set(v_json, array['shifts', v_key, 'servers'], '{}'::jsonb); end if;
  if jsonb_typeof(v_json #> array['shifts', v_key, 'bar']) is distinct from 'object' then v_json := jsonb_set(v_json, array['shifts', v_key, 'bar'], '{"net":0,"cash":0,"cc":0}'::jsonb); end if;
  if jsonb_typeof(v_json #> array['shifts', v_key, 'positions']) is distinct from 'object' then v_json := jsonb_set(v_json, array['shifts', v_key, 'positions'], '{}'::jsonb); end if;
  if v_new is null then v_json := v_json #- v_path;
  else
    v_json := jsonb_set(v_json, v_path, jsonb_build_object('position', v_new, 'from', coalesce(v_from, ''), 'by', p_actor, 'byName', coalesce(p_actor_name, ''), 'byKind', p_actor_kind, 'at', to_char(now() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')));
  end if;
  update public.tip_periods set shifts_json = v_json, updated_at = now() where location_id = p_location and period_start = p_period_start;
  insert into public.tip_input_log (location_id, period_start, business_date, meal, subject, field, action, old_value, new_value, detail, actor_id, actor_name, actor_kind)
  values (p_location, p_period_start, p_date, p_meal, v_subject, 'position', 'position', null, null, coalesce(v_old, nullif(v_from, ''), 'schedule') || ' -> ' || coalesce(v_new, 'schedule'), p_actor, p_actor_name, p_actor_kind);
  return jsonb_build_object('ok', true, 'changed', true);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.tip_set_bar_role(p_location uuid, p_period_start date, p_period_end date, p_date date, p_meal text, p_subject text, p_bar_role text, p_from text, p_actor uuid, p_actor_name text, p_actor_kind text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_status  text; v_json jsonb;
  v_key     text := to_char(p_date, 'YYYY-MM-DD') || '|' || coalesce(p_meal, '');
  v_subject text := lower(coalesce(p_subject, ''));
  v_new     text := nullif(lower(btrim(coalesce(p_bar_role, ''))), '');
  v_old     text; v_from text; v_path text[];
begin
  if p_meal is null or not public.tip_meal_ok(p_location, p_date, p_meal) then return jsonb_build_object('ok', false, 'error', 'bad_meal'); end if;
  if p_actor_kind is null or p_actor_kind not in ('employee', 'manager') then return jsonb_build_object('ok', false, 'error', 'bad_actor'); end if;
  if v_subject !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then return jsonb_build_object('ok', false, 'error', 'bad_subject'); end if;
  if v_new is not null and v_new not in ('lead', 'support') then return jsonb_build_object('ok', false, 'error', 'bad_bar_role'); end if;
  if p_date < p_period_start or p_date > p_period_end then return jsonb_build_object('ok', false, 'error', 'bad_date'); end if;
  insert into public.tip_periods (location_id, period_start, period_end, status, frequency, shifts_json)
  values (p_location, p_period_start, p_period_end, 'open', 'biweekly', '{}'::jsonb)
  on conflict (location_id, period_start) do nothing;
  select status, shifts_json into v_status, v_json from public.tip_periods
  where location_id = p_location and period_start = p_period_start for update;
  if v_status = 'finalized' then return jsonb_build_object('ok', false, 'error', 'period_finalized'); end if;
  if exists (select 1 from public.location_closed_days where location_id = p_location and closed_date = p_date) then
    return jsonb_build_object('ok', false, 'error', 'day_closed'); end if;
  if exists (select 1 from public.tip_day_approvals where location_id = p_location and period_start = p_period_start and business_date = p_date and approved_at is not null) then
    return jsonb_build_object('ok', false, 'error', 'day_approved'); end if;
  v_json := case when jsonb_typeof(v_json) = 'object' then v_json else '{}'::jsonb end;
  v_path := array['shifts', v_key, 'barRoles', v_subject];
  v_old  := v_json #>> (v_path || 'role'::text);
  if v_old is not distinct from v_new then return jsonb_build_object('ok', true, 'changed', false); end if;
  v_from := coalesce(v_json #>> (v_path || 'from'::text), nullif(lower(btrim(coalesce(p_from, ''))), ''));
  if jsonb_typeof(v_json -> 'shifts') is distinct from 'object' then v_json := jsonb_set(v_json, '{shifts}', '{}'::jsonb); end if;
  if jsonb_typeof(v_json #> array['shifts', v_key]) is distinct from 'object' then v_json := jsonb_set(v_json, array['shifts', v_key], '{}'::jsonb); end if;
  if jsonb_typeof(v_json #> array['shifts', v_key, 'servers']) is distinct from 'object' then v_json := jsonb_set(v_json, array['shifts', v_key, 'servers'], '{}'::jsonb); end if;
  if jsonb_typeof(v_json #> array['shifts', v_key, 'bar']) is distinct from 'object' then v_json := jsonb_set(v_json, array['shifts', v_key, 'bar'], '{"net":0,"cash":0,"cc":0}'::jsonb); end if;
  if jsonb_typeof(v_json #> array['shifts', v_key, 'barRoles']) is distinct from 'object' then v_json := jsonb_set(v_json, array['shifts', v_key, 'barRoles'], '{}'::jsonb); end if;
  if v_new is null then v_json := v_json #- v_path;
  else
    v_json := jsonb_set(v_json, v_path, jsonb_build_object('role', v_new, 'from', coalesce(v_from, ''), 'by', p_actor, 'byName', coalesce(p_actor_name, ''), 'byKind', p_actor_kind, 'at', to_char(now() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')));
  end if;
  update public.tip_periods set shifts_json = v_json, updated_at = now() where location_id = p_location and period_start = p_period_start;
  insert into public.tip_input_log (location_id, period_start, business_date, meal, subject, field, action, old_value, new_value, detail, actor_id, actor_name, actor_kind)
  values (p_location, p_period_start, p_date, p_meal, v_subject, 'barrole', 'barrole', null, null, coalesce(v_old, nullif(v_from, ''), 'default') || ' -> ' || coalesce(v_new, 'default'), p_actor, p_actor_name, p_actor_kind);
  return jsonb_build_object('ok', true, 'changed', true);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.tip_pin_write(p_person uuid, p_action text, p_hash text, p_actor uuid, p_actor_name text, p_access_default boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare r public.person_pins;
begin
  if p_action is null or p_action not in ('self_set', 'set', 'reset') then return jsonb_build_object('ok', false, 'error', 'bad_action'); end if;
  if p_action in ('self_set', 'set') and (p_hash is null or p_hash !~ '^scrypt\$') then return jsonb_build_object('ok', false, 'error', 'bad_hash'); end if;
  if not exists (select 1 from public.profiles where id = p_person) then return jsonb_build_object('ok', false, 'error', 'no_person'); end if;
  insert into public.person_pins (person_id, access_enabled) values (p_person, coalesce(p_access_default, true)) on conflict (person_id) do nothing;
  select * into r from public.person_pins where person_id = p_person for update;
  if p_action = 'self_set' and r.pin_hash is not null then return jsonb_build_object('ok', false, 'error', 'already_set'); end if;
  if p_action = 'reset' then
    update public.person_pins set pin_hash = null, pin_set_at = null, reset_by = p_actor, reset_at = now(), updated_at = now() where person_id = p_person;
  else
    update public.person_pins set pin_hash = p_hash, pin_set_at = now(), updated_at = now() where person_id = p_person;
  end if;
  insert into public.person_pin_log (person_id, action, actor_id, actor_name) values (p_person, p_action, p_actor, nullif(btrim(coalesce(p_actor_name, '')), ''));
  return jsonb_build_object('ok', true);
end; $function$
;

CREATE OR REPLACE FUNCTION public.tip_set_pay_status(p_location uuid, p_period_start date, p_period_end date, p_date date, p_meal text, p_subject text, p_pay_status text, p_from text, p_actor uuid, p_actor_name text, p_actor_kind text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_status    text;
  v_json      jsonb;
  v_key       text := to_char(p_date, 'YYYY-MM-DD') || '|' || coalesce(p_meal, '');
  v_subject   text := lower(coalesce(p_subject, ''));
  v_ovkey     text;
  v_new       text := nullif(lower(btrim(coalesce(p_pay_status, ''))), '');
  v_old       text;
  v_old_status_adj  text;
  v_old_frac  numeric;
  v_path      text[];
begin
  if p_meal is null or not public.tip_meal_ok(p_location, p_date, p_meal) then
    return jsonb_build_object('ok', false, 'error', 'bad_meal');
  end if;
  if p_actor_kind is null or p_actor_kind not in ('employee', 'manager') then
    return jsonb_build_object('ok', false, 'error', 'bad_actor');
  end if;
  if v_subject !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return jsonb_build_object('ok', false, 'error', 'bad_subject');
  end if;
  if v_new is null or v_new not in ('full', 'half', 'left_early') then
    return jsonb_build_object('ok', false, 'error', 'bad_pay_status');
  end if;
  if p_date < p_period_start or p_date > p_period_end then
    return jsonb_build_object('ok', false, 'error', 'bad_date');
  end if;

  v_ovkey := v_key || '|' || v_subject;

  insert into public.tip_periods (location_id, period_start, period_end, status, frequency, shifts_json)
  values (p_location, p_period_start, p_period_end, 'open', 'biweekly', '{}'::jsonb)
  on conflict (location_id, period_start) do nothing;

  select status, shifts_json into v_status, v_json
  from public.tip_periods
  where location_id = p_location and period_start = p_period_start
  for update;

  if v_status = 'finalized' then
    return jsonb_build_object('ok', false, 'error', 'period_finalized');
  end if;
  if exists (select 1 from public.location_closed_days where location_id = p_location and closed_date = p_date) then
    return jsonb_build_object('ok', false, 'error', 'day_closed');
  end if;
  if exists (
    select 1 from public.tip_day_approvals
    where location_id = p_location and period_start = p_period_start
      and business_date = p_date and approved_at is not null
  ) then
    return jsonb_build_object('ok', false, 'error', 'day_approved');
  end if;

  v_json := case when jsonb_typeof(v_json) = 'object' then v_json else '{}'::jsonb end;

  -- Derive the CURRENT status from the real math fields (statusAdj / payFraction), not from the
  -- audit record — an admin using the calculator's own Call-off toggle / %-pay field changes
  -- those directly without going through this function, so the audit record can be stale.
  v_old_status_adj := v_json #>> array['statusAdj', v_ovkey];
  v_old_frac       := nullif(v_json #>> array['payFraction', v_ovkey], '')::numeric;
  v_old := case
    when v_old_status_adj = 'off' then 'left_early'
    when v_old_frac is not null and v_old_frac < 1 then 'half'
    else 'full'
  end;

  if v_old = v_new then
    return jsonb_build_object('ok', true, 'changed', false);
  end if;

  -- jsonb_set requires the parent object to already exist.
  if jsonb_typeof(v_json -> 'statusAdj') is distinct from 'object' then
    v_json := jsonb_set(v_json, '{statusAdj}', '{}'::jsonb);
  end if;
  if jsonb_typeof(v_json -> 'payFraction') is distinct from 'object' then
    v_json := jsonb_set(v_json, '{payFraction}', '{}'::jsonb);
  end if;

  -- The actual payout math: EXACTLY the fields tip_save_adjustments / the admin calculator
  -- already read and write. No new math.
  if v_new = 'left_early' then
    v_json := jsonb_set(v_json, array['statusAdj', v_ovkey], '"off"'::jsonb);
    v_json := v_json #- array['payFraction', v_ovkey];
  elsif v_new = 'half' then
    v_json := v_json #- array['statusAdj', v_ovkey];
    v_json := jsonb_set(v_json, array['payFraction', v_ovkey], '0.5'::jsonb);
  else -- full
    v_json := v_json #- array['statusAdj', v_ovkey];
    v_json := v_json #- array['payFraction', v_ovkey];
  end if;

  -- The audit trail (who / when), alongside positions / barRoles — read only for the red alert.
  v_path := array['shifts', v_key, 'payStatus', v_subject];
  if jsonb_typeof(v_json -> 'shifts') is distinct from 'object' then
    v_json := jsonb_set(v_json, '{shifts}', '{}'::jsonb);
  end if;
  if jsonb_typeof(v_json #> array['shifts', v_key]) is distinct from 'object' then
    v_json := jsonb_set(v_json, array['shifts', v_key], '{}'::jsonb);
  end if;
  if jsonb_typeof(v_json #> array['shifts', v_key, 'servers']) is distinct from 'object' then
    v_json := jsonb_set(v_json, array['shifts', v_key, 'servers'], '{}'::jsonb);
  end if;
  if jsonb_typeof(v_json #> array['shifts', v_key, 'bar']) is distinct from 'object' then
    v_json := jsonb_set(v_json, array['shifts', v_key, 'bar'], '{"net":0,"cash":0,"cc":0}'::jsonb);
  end if;
  if jsonb_typeof(v_json #> array['shifts', v_key, 'payStatus']) is distinct from 'object' then
    v_json := jsonb_set(v_json, array['shifts', v_key, 'payStatus'], '{}'::jsonb);
  end if;
  v_json := jsonb_set(
    v_json, v_path,
    jsonb_build_object(
      'status', v_new,
      'from', v_old,
      'by', p_actor,
      'byName', coalesce(p_actor_name, ''),
      'byKind', p_actor_kind,
      'at', to_char(now() at time zone 'utc', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')
    )
  );

  update public.tip_periods
  set shifts_json = v_json, updated_at = now()
  where location_id = p_location and period_start = p_period_start;

  insert into public.tip_input_log
    (location_id, period_start, business_date, meal, subject, field, action,
     old_value, new_value, detail, actor_id, actor_name, actor_kind)
  values
    (p_location, p_period_start, p_date, p_meal, v_subject, 'paystatus', 'paystatus',
     null, null, v_old || ' -> ' || v_new,
     p_actor, p_actor_name, p_actor_kind);

  return jsonb_build_object('ok', true, 'changed', true);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.tip_set_person_entry(p_location uuid, p_period_start date, p_period_end date, p_date date, p_meal text, p_subject text, p_net numeric, p_cash numeric, p_sc numeric, p_cc numeric, p_flag text, p_note text, p_actor uuid, p_actor_name text, p_actor_kind text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  r      jsonb;
  fields text[]    := array['net', 'cash', 'sc', 'cc'];
  vals   numeric[] := array[p_net, p_cash, p_sc, p_cc];
  i      int;
begin
  if lower(coalesce(p_subject, '')) !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    return jsonb_build_object('ok', false, 'error', 'bad_subject');
  end if;
  if nullif(lower(coalesce(p_flag, '')), '') is not null
     and lower(p_flag) not in ('pdr', 'floater', 'bar_direct') then
    return jsonb_build_object('ok', false, 'error', 'bad_flag');
  end if;

  for i in 1 .. 4 loop
    r := public.tip_set_cell(p_location, p_period_start, p_period_end, p_date, p_meal,
                             p_subject, fields[i], vals[i], p_actor, p_actor_name, p_actor_kind);
    if not coalesce((r ->> 'ok')::boolean, false) then
      if i = 1 then
        return r;
      end if;
      raise exception 'tip_set_person_entry: % failed: %', fields[i], r::text;
    end if;
  end loop;

  r := public.tip_set_flag(p_location, p_period_start, p_period_end, p_date, p_meal,
                           p_subject, p_flag, p_actor, p_actor_name, p_actor_kind);
  if not coalesce((r ->> 'ok')::boolean, false) then
    raise exception 'tip_set_person_entry: flag failed: %', r::text;
  end if;

  insert into public.tip_entry_notes
    (location_id, period_start, business_date, meal, subject, note, updated_by, updated_at)
  values
    (p_location, p_period_start, p_date, p_meal, lower(p_subject),
     left(coalesce(p_note, ''), 500), p_actor, now())
  on conflict (location_id, period_start, business_date, meal, subject)
  do update set note = excluded.note, updated_by = excluded.updated_by, updated_at = now();

  return jsonb_build_object('ok', true);
end;
$function$
;
