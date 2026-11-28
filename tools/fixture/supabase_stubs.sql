-- Minimal stand-ins for the Supabase pieces the migration depends on. TEST ONLY.
do $$ begin
  if not exists (select 1 from pg_roles where rolname = 'anon') then create role anon nologin; end if;
  if not exists (select 1 from pg_roles where rolname = 'authenticated') then create role authenticated nologin; end if;
end $$;
create schema if not exists auth;
create table if not exists auth.users (id uuid primary key);
create or replace function auth.uid() returns uuid language sql stable as
$$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
grant usage on schema auth, public to anon, authenticated;
grant execute on function auth.uid() to anon, authenticated;
create table if not exists public.profiles (id uuid primary key, is_suspended boolean not null default false);
create table if not exists public.tournaments (id uuid primary key, organizer_id uuid not null, is_published boolean not null default false);
create table if not exists public.teams (id uuid primary key, name text not null, logo_path text);
create table if not exists public.team_registrations (tournament_id uuid, team_id uuid, status text);
