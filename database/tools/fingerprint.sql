-- fingerprint.sql  |  one-row JSON summary + md5 hashes of the whole Sophra schema.
-- Run against ANY database (live Supabase, or a fresh bootstrap in CI) and compare with
-- database/fingerprint.json. Same counts + same hashes = same schema. Read-only.
-- Ad-hoc backup tables (public._backup_*, public.backup_*, beverage._bak_*) are ignored on purpose.

with rel as (
  select c.oid, n.nspname, c.relname, c.relacl, c.relowner
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where c.relkind = 'r' and n.nspname in ('public', 'beverage')
    and c.relname !~ '^_?backup' and c.relname !~ '^_bak'
),
fn as (
  select p.oid, n.nspname, p.proname, pg_get_function_identity_arguments(p.oid) as args, p.proacl, p.proowner
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname in ('public', 'beverage') and p.prokind = 'f'
    and not exists (select 1 from pg_depend d where d.objid = p.oid and d.deptype = 'e')
)
select jsonb_pretty(jsonb_build_object(
  'tables_public',   (select count(*) from rel where nspname = 'public'),
  'tables_beverage', (select count(*) from rel where nspname = 'beverage'),
  'columns',         (select count(*) from pg_attribute a join rel on rel.oid = a.attrelid where a.attnum > 0 and not a.attisdropped),
  'constraints',     (select count(*) from pg_constraint co join rel on rel.oid = co.conrelid),
  'indexes',         (select count(*) from pg_index i join rel on rel.oid = i.indrelid),
  'functions',       (select count(*) from fn),
  'triggers',        (select count(*) from pg_trigger g join rel on rel.oid = g.tgrelid where not g.tgisinternal)
                     + (select count(*) from pg_trigger g join pg_class c on c.oid = g.tgrelid join pg_namespace n on n.oid = c.relnamespace where n.nspname = 'auth' and not g.tgisinternal),
  'rls_enabled',     (select count(*) from pg_class c join rel on rel.oid = c.oid where c.relrowsecurity),
  'policies',        (select count(*) from pg_policies pl join rel on rel.nspname = pl.schemaname and rel.relname = pl.tablename),
  'realtime_tables', (select coalesce(string_agg(schemaname || '.' || tablename, ',' order by schemaname, tablename), '') from pg_publication_tables where pubname = 'supabase_realtime'),
  'storage_buckets', (select coalesce(string_agg(id, ',' order by id), '') from storage.buckets),
  'md5_columns',     (select md5(coalesce(string_agg(format('%s.%s.%s:%s:%s:%s:%s', rel.nspname, rel.relname, a.attname, format_type(a.atttypid, a.atttypmod), a.attnotnull, coalesce(pg_get_expr(d.adbin, d.adrelid), ''), a.attidentity), E'\n' order by rel.nspname, rel.relname, a.attname), '')) from pg_attribute a join rel on rel.oid = a.attrelid left join pg_attrdef d on d.adrelid = a.attrelid and d.adnum = a.attnum where a.attnum > 0 and not a.attisdropped),
  'md5_constraints', (select md5(coalesce(string_agg(format('%s.%s:%s:%s', rel.nspname, rel.relname, co.conname, pg_get_constraintdef(co.oid)), E'\n' order by rel.nspname, rel.relname, co.conname), '')) from pg_constraint co join rel on rel.oid = co.conrelid),
  'md5_indexes',     (select md5(coalesce(string_agg(pg_get_indexdef(i.indexrelid), E'\n' order by pg_get_indexdef(i.indexrelid) collate "C"), '')) from pg_index i join rel on rel.oid = i.indrelid),
  'md5_functions',   (select md5(coalesce(string_agg(pg_get_functiondef(fn.oid), E'\n' order by fn.nspname, fn.proname, fn.args), '')) from fn),
  'md5_triggers',    (select md5(coalesce(string_agg(t, E'\n' order by t), '')) from (
                        select regexp_replace(pg_get_triggerdef(g.oid), '^CREATE TRIGGER ', '') t from pg_trigger g join rel on rel.oid = g.tgrelid where not g.tgisinternal
                        union all
                        select regexp_replace(pg_get_triggerdef(g.oid), '^CREATE TRIGGER ', '') from pg_trigger g join pg_class c on c.oid = g.tgrelid join pg_namespace n on n.oid = c.relnamespace where n.nspname = 'auth' and not g.tgisinternal) x),
  'md5_policies',    (select md5(coalesce(string_agg(format('%s.%s:%s:%s:%s:%s:%s:%s', pl.schemaname, pl.tablename, pl.policyname, pl.permissive, pl.cmd, array_to_string(pl.roles, ','), coalesce(pl.qual, ''), coalesce(pl.with_check, '')), E'\n' order by pl.schemaname, pl.tablename, pl.policyname), '')) from pg_policies pl join rel on rel.nspname = pl.schemaname and rel.relname = pl.tablename),
  'md5_table_grants',(select md5(coalesce(string_agg(format('%s.%s:%s:%s', rel.nspname, rel.relname, pg_get_userbyid(x.grantee), x.privilege_type), E'\n' order by rel.nspname, rel.relname, pg_get_userbyid(x.grantee), x.privilege_type), '')) from rel, lateral aclexplode(coalesce(rel.relacl, acldefault('r', rel.relowner))) x where pg_get_userbyid(x.grantee) in ('anon', 'authenticated', 'service_role')),
  'md5_function_exec', (select md5(coalesce(string_agg(format('%s.%s(%s):public=%s,anon=%s,authenticated=%s,service_role=%s', fn.nspname, fn.proname, fn.args,
                          exists (select 1 from aclexplode(coalesce(fn.proacl, acldefault('f', fn.proowner))) a where a.grantee = 0 and a.privilege_type = 'EXECUTE'),
                          has_function_privilege('anon', fn.oid, 'execute'), has_function_privilege('authenticated', fn.oid, 'execute'), has_function_privilege('service_role', fn.oid, 'execute')),
                          E'\n' order by fn.nspname, fn.proname, fn.args), '')) from fn)
)) as fingerprint;
