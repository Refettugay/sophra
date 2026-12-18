-- 60_triggers.sql  |  phase 60: triggers on public/beverage tables (13)
-- Generated from the live catalog (2026-12-08). Do not hand-edit: see database/README.md, "Refreshing the snapshot".

CREATE TRIGGER trg_profiles_offboard_auth_lock AFTER UPDATE OF offboarded_at ON public.profiles FOR EACH ROW EXECUTE FUNCTION profiles_offboard_auth_lock();
CREATE TRIGGER trg_shifts_block_removed_staff BEFORE INSERT OR UPDATE OF user_id, shift_date ON public.shifts FOR EACH ROW EXECUTE FUNCTION shifts_block_removed_staff();
CREATE TRIGGER schedule_templates_touch BEFORE UPDATE ON public.schedule_templates FOR EACH ROW EXECUTE FUNCTION schedule_templates_touch_updated_at();
CREATE TRIGGER trg_sync_profile_app_access AFTER UPDATE OF role ON public.profiles FOR EACH ROW EXECUTE FUNCTION sync_profile_app_access_from_profile_role();
CREATE TRIGGER duty_lists_touch BEFORE UPDATE ON public.duty_lists FOR EACH ROW EXECUTE FUNCTION duty_touch_updated();
CREATE TRIGGER duty_tasks_touch BEFORE UPDATE ON public.duty_tasks FOR EACH ROW EXECUTE FUNCTION duty_touch_updated();
CREATE TRIGGER bar_recipe_change_log_no_update_delete BEFORE DELETE OR UPDATE ON beverage.bar_recipe_change_log FOR EACH ROW EXECUTE FUNCTION beverage.bar_recipe_change_log_immutable();
CREATE TRIGGER bar_recipe_change_log_no_truncate BEFORE TRUNCATE ON beverage.bar_recipe_change_log FOR EACH STATEMENT EXECUTE FUNCTION beverage.bar_recipe_change_log_immutable();
CREATE TRIGGER clock_fix_before_insert BEFORE INSERT ON public.clock_fix_requests FOR EACH ROW EXECUTE FUNCTION clock_fix_before_insert();
CREATE TRIGGER clock_fix_before_update BEFORE UPDATE ON public.clock_fix_requests FOR EACH ROW EXECUTE FUNCTION clock_fix_before_update();
CREATE TRIGGER clock_fix_after_write AFTER INSERT OR UPDATE ON public.clock_fix_requests FOR EACH ROW EXECUTE FUNCTION clock_fix_after_write();
CREATE TRIGGER clock_fix_no_delete BEFORE DELETE ON public.clock_fix_requests FOR EACH ROW EXECUTE FUNCTION clock_fix_block_change();
CREATE TRIGGER clock_fix_log_append_only BEFORE DELETE OR UPDATE ON public.clock_fix_request_log FOR EACH ROW WHEN ((pg_trigger_depth() < 1)) EXECUTE FUNCTION clock_fix_block_change();
