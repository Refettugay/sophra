-- 82_function_grants.sql  |  phase 82: who may EXECUTE which function (security-critical)
-- Postgres grants EXECUTE to PUBLIC by default. Live Sophra revokes that on everything below,
-- so a fresh database must do the same or the tip writers become callable by any signed-in user.
-- Resolved by name so every overload (e.g. tip_set_person_entry, _v2, _v3) is covered.
-- Functions not listed keep the default grants (public, anon, authenticated, service_role).

do $acl$
declare r record;
begin
  -- service_role only: server-side writers, trigger functions, kiosk reads
  for r in
    select p.oid::regprocedure as sig
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname = any (array[
      'clock_fix_after_write','clock_fix_before_insert','clock_fix_before_update','clock_fix_block_change',
      'duty_touch_updated','kiosk_schedule_day','profiles_offboard_auth_lock','recipe_access_positions',
      'set_position_recipe_access','shifts_block_removed_staff','tip_adj_merge','tip_meze_guard','tip_pin_write',
      'tip_save_adjustments','tip_save_meze_adjustments','tip_set_bar_role','tip_set_cell','tip_set_day_approval',
      'tip_set_flag','tip_set_meze_cell','tip_set_meze_off','tip_set_meze_person_entry','tip_set_meze_role',
      'tip_set_meze_shift_note','tip_set_pay_status','tip_set_person_entry','tip_set_person_entry_v2',
      'tip_set_person_entry_v3','tip_set_position'])
  loop
    execute format('revoke all on function %s from public, anon, authenticated', r.sig);
    execute format('grant execute on function %s to service_role', r.sig);
  end loop;

  -- authenticated + service_role: manager actions that check the caller's role inside the function
  for r in
    select p.oid::regprocedure as sig
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname = any (array[
      'archive_team_member','close_day_remove_shifts','delete_team_member_permanently','duty_move_task',
      'duty_reorder_tasks','offboard_guard','offboard_preview','offboard_team_member','profile_has_history',
      'reopen_day','restore_team_member','set_day_closed'])
  loop
    execute format('revoke all on function %s from public, anon', r.sig);
    execute format('grant execute on function %s to authenticated, service_role', r.sig);
  end loop;
end
$acl$;
