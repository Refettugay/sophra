-- 85_realtime_storage.sql  |  phase 85: realtime publication + storage bucket
-- Generated from the live catalog (2026-12-08). Do not hand-edit: see database/README.md, "Refreshing the snapshot".

alter publication supabase_realtime add table public.bulk_ops, public.duty_lists, public.duty_low_flags, public.duty_signoffs, public.duty_tasks, public.lineup_call_ins, public.lineup_call_offs, public.lineup_labor_budgets, public.lineup_labor_targets, public.shift_duty_stations;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values ('bar-recipe-photos', 'bar-recipe-photos', 'f', '2097152', '{image/jpeg}') on conflict (id) do nothing;
