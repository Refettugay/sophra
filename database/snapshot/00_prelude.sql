-- 00_prelude.sql  |  phase 00: safety guard, schemas, extensions
-- Run this snapshot against an EMPTY Supabase database only. It is not idempotent on purpose:
-- a half-applied or already-populated database must be fixed, never silently re-run.

do $guard$
begin
  if to_regclass('public.profiles') is not null or to_regclass('beverage."Organization"') is not null then
    raise exception 'sophra snapshot refused: public.profiles or beverage."Organization" already exists. Use database/migrations on an existing database.';
  end if;
end
$guard$;

create schema if not exists beverage;
create extension if not exists pgcrypto with schema extensions;
create extension if not exists "uuid-ossp" with schema extensions;
