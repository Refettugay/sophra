-- 65_auth_trigger.sql  |  phase 65: trigger on auth.users (needs the Supabase auth schema)
-- Generated from the live catalog (2026-12-08). Do not hand-edit: see database/README.md, "Refreshing the snapshot".

CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION handle_new_user();
