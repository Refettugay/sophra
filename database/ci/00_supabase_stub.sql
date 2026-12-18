-- 00_supabase_stub.sql  |  CI ONLY. Never run this on a real Supabase project (it already has all of this).
-- Recreates the small slice of Supabase that the Sophra snapshot depends on, in plain Postgres:
-- roles, the auth schema (users / sessions / refresh_tokens / uid()), the extensions schema,
-- storage.buckets and the supabase_realtime publication.
-- If a Supabase upgrade changes something the snapshot uses, this file is where CI will tell you.

do $r$
begin
  if not exists (select 1 from pg_roles where rolname = 'anon')          then create role anon nologin;          end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'service_role')  then create role service_role nologin bypassrls; end if;
end
$r$;

create schema if not exists extensions;
create schema if not exists auth;
create schema if not exists storage;

create table auth.users (
  id uuid primary key default gen_random_uuid(),
  email text,
  raw_user_meta_data jsonb not null default '{}'::jsonb,
  banned_until timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table auth.sessions (id uuid primary key default gen_random_uuid(), user_id uuid not null);
create table auth.refresh_tokens (id bigserial primary key, user_id text not null);

create function auth.uid() returns uuid language sql stable as
$$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;

create table storage.buckets (
  id text primary key,
  name text not null,
  public boolean default false,
  file_size_limit bigint,
  allowed_mime_types text[]
);

create publication supabase_realtime;
