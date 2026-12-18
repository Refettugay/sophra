-- fingerprint-detail.sql | per-table breakdown of the two hardest hashes, to locate a mismatch.
-- Run on production and on a fresh build; diff the two outputs. Read-only.
with rel as (
  select c.oid, n.nspname, c.relname, c.relacl, c.relowner
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where c.relkind = 'r' and n.nspname in ('public', 'beverage')
    and c.relname !~ '^_?backup' and c.relname !~ '^_bak'
)
select rel.nspname || '.' || rel.relname as tbl,
  left(md5(coalesce((select string_agg(pg_get_indexdef(i.indexrelid), E'\n' order by pg_get_indexdef(i.indexrelid)) from pg_index i where i.indrelid = rel.oid), '')), 8) as idx,
  left(md5(coalesce((select string_agg(pg_get_userbyid(x.grantee) || ':' || x.privilege_type, ',' order by pg_get_userbyid(x.grantee), x.privilege_type)
        from aclexplode(coalesce(rel.relacl, acldefault('r', rel.relowner))) x where pg_get_userbyid(x.grantee) in ('anon', 'authenticated', 'service_role')), '')), 8) as gr
from rel order by 1;
