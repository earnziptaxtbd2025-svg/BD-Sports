-- Schema-independent Supabase security audit. READ-ONLY (SELECT only).
-- Run in Supabase SQL editor or: psql "$DATABASE_URL" -f sql/01_rls_audit.sql
-- Every row returned by checks 1-4 is a finding to log in the Bugs sheet.

-- 1) Public tables WITHOUT Row Level Security  (CRITICAL if exposed via API)
select 'RLS_DISABLED' as finding, schemaname, tablename
from pg_tables
where schemaname = 'public' and rowsecurity = false;

-- 2) Tables with RLS enabled but NO policies (nobody can access: usually a bug)
select 'RLS_NO_POLICY' as finding, c.relname as tablename
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and c.relkind = 'r' and c.relrowsecurity
  and not exists (select 1 from pg_policies p where p.schemaname = 'public' and p.tablename = c.relname);

-- 3) Write policies that allow everyone (USING / WITH CHECK = true) or the anon role
select 'OVERLY_PERMISSIVE_WRITE_POLICY' as finding, schemaname, tablename, policyname, cmd, roles, qual, with_check
from pg_policies
where schemaname = 'public'
  and cmd in ('INSERT', 'UPDATE', 'DELETE', 'ALL')
  and (coalesce(qual, '') in ('true', '(true)') or coalesce(with_check, '') in ('true', '(true)')
       or 'anon' = any (roles));

-- 4) SECURITY DEFINER functions without a fixed search_path
select 'DEFINER_WITHOUT_SEARCH_PATH' as finding, n.nspname, p.proname
from pg_proc p join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' and p.prosecdef
  and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) cfg where cfg like 'search_path=%');

-- 5) Informational: what the anon role can write directly (review each manually)
select 'ANON_PRIVILEGES' as info, table_name, privilege_type
from information_schema.role_table_grants
where grantee = 'anon' and table_schema = 'public' and privilege_type in ('INSERT', 'UPDATE', 'DELETE');

-- 6) Informational: all policies for manual review against the role matrix
select schemaname, tablename, policyname, cmd, roles, qual, with_check
from pg_policies where schemaname = 'public' order by tablename, cmd;
