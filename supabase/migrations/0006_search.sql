-- 0004_search.sql
-- Step 1.6: server side search and filter for tournaments and teams.
-- Safe to run more than once.
--
-- The functions run with the caller's rights (security invoker), so the
-- existing row level security decides which rows can be seen. Nothing here
-- changes any policy.
--
-- REQUIRED COLUMNS (created by Steps 1.2, 1.3 and 1.7; this file does not
-- create them, so it never fights with those steps):
--   public.tournaments: id, name, sport, status, format, entry_fee,
--     prize_total, prize_info, start_date, end_date, poster_url,
--     village_name, ground_name, area_name,
--     division_id, district_id, upazila_id, union_id, village_id
--   public.teams: id, name, sport, logo_url, village_name, area_name,
--     division_id, district_id, upazila_id, union_id, village_id
-- The check in section 1 prints a NOTICE for every missing column.
-- Rules used by the functions:
--   free = entry_fee = 0, paid = entry_fee > 0 (null fee is in neither).
--   Only these statuses can be found: published, registration_open,
--   registration_closed, ongoing, completed.
--   Date filter keeps tournaments whose date range overlaps the filter range;
--   tournaments with no dates are left out when a date filter is on.

-- 1. Column check (notice only) ---------------------------------------

do $$
declare
  r record;
begin
  for r in
    select t.tbl, c.col
    from (values
      ('tournaments', 'id'), ('tournaments', 'name'), ('tournaments', 'sport'),
      ('tournaments', 'status'), ('tournaments', 'format'),
      ('tournaments', 'entry_fee'), ('tournaments', 'prize_total'),
      ('tournaments', 'prize_info'), ('tournaments', 'start_date'),
      ('tournaments', 'end_date'), ('tournaments', 'poster_url'),
      ('tournaments', 'village_name'), ('tournaments', 'ground_name'),
      ('tournaments', 'area_name'), ('tournaments', 'division_id'),
      ('tournaments', 'district_id'), ('tournaments', 'upazila_id'),
      ('tournaments', 'union_id'), ('tournaments', 'village_id'),
      ('teams', 'id'), ('teams', 'name'), ('teams', 'sport'),
      ('teams', 'logo_url'), ('teams', 'village_name'), ('teams', 'area_name'),
      ('teams', 'division_id'), ('teams', 'district_id'),
      ('teams', 'upazila_id'), ('teams', 'union_id'), ('teams', 'village_id')
    ) as c(tbl, col)
    join (values ('tournaments'), ('teams')) as t(tbl) on t.tbl = c.tbl
    where to_regclass('public.' || c.tbl) is null
       or not exists (
         select 1 from information_schema.columns i
         where i.table_schema = 'public'
           and i.table_name = c.tbl and i.column_name = c.col)
  loop
    raise notice 'search: missing %.% (search will fail until it exists)',
      r.tbl, r.col;
  end loop;
end
$$;

-- 2. Text search indexes (only when pg_trgm exists) ---------------------

do $$
declare
  v_schema text;
  r record;
begin
  select n.nspname into v_schema
    from pg_extension e join pg_namespace n on n.oid = e.extnamespace
   where e.extname = 'pg_trgm';
  if v_schema is null then
    raise notice 'search: pg_trgm is not enabled; searches still work but are slower on big tables. Enable it in Dashboard > Database > Extensions.';
    return;
  end if;
  for r in
    select * from (values
      ('tournaments', 'name'), ('tournaments', 'village_name'),
      ('tournaments', 'ground_name'), ('tournaments', 'area_name'),
      ('teams', 'name'), ('teams', 'village_name'), ('teams', 'area_name')
    ) as x(tbl, col)
  loop
    begin
      execute format(
        'create index if not exists %I on public.%I using gin (%I %I.gin_trgm_ops)',
        'search_trgm_' || r.tbl || '_' || r.col, r.tbl, r.col, v_schema);
    exception when others then
      raise notice 'search: index on %.% skipped (%)', r.tbl, r.col, sqlerrm;
    end;
  end loop;
end
$$;

-- Step 1.6 on this project's tournaments table (0003): the search reads this view, so
-- the column names it expects stay the same. Location ids and poster addresses do not
-- exist in the project yet, so they are empty (the location filter by id finds nothing
-- until locations get ids). Village, ground and area text come from the saved JSON.
create or replace view public.search_tournaments_v with (security_invoker = true) as
select t.id,
       t.name,
       t.sport,
       t.status,
       t.format,
       t.entry_fee::numeric as entry_fee,
       (coalesce(t.champion_prize, 0) + coalesce(t.runner_up_prize, 0)
         + coalesce(t.third_prize, 0))::numeric as prize_total,
       t.prize_note as prize_info,
       t.start_date,
       t.end_date,
       null::text as poster_url,
       t.area ->> 'village' as village_name,
       t.ground ->> 'name' as ground_name,
       coalesce(t.area ->> 'upazila', t.area ->> 'union', t.area ->> 'area') as area_name,
       null::uuid as division_id,
       null::uuid as district_id,
       null::uuid as upazila_id,
       null::uuid as union_id,
       null::uuid as village_id
  from public.tournaments t;

-- 3. Tournament search ---------------------------------------------------

create or replace function public.search_tournaments(
  p_query text default null,
  p_sports text[] default null,
  p_statuses text[] default null,
  p_fee text default 'all',
  p_formats text[] default null,
  p_prize text default 'any',
  p_min_prize numeric default null,
  p_max_prize numeric default null,
  p_start date default null,
  p_end date default null,
  p_division_id uuid default null,
  p_district_id uuid default null,
  p_upazila_id uuid default null,
  p_union_id uuid default null,
  p_village_id uuid default null,
  p_limit integer default 20,
  p_offset integer default 0
)
returns table (
  id text,
  name text,
  sport text,
  status text,
  format text,
  entry_fee numeric,
  prize_total numeric,
  prize_info text,
  start_date date,
  end_date date,
  poster_url text,
  village_name text,
  ground_name text,
  area_name text,
  division_id uuid,
  district_id uuid,
  upazila_id uuid,
  union_id uuid,
  village_id uuid
)
language plpgsql
stable
security invoker
set search_path = public
as $$
#variable_conflict use_column
declare
  v_q text := nullif(btrim(left(coalesce(p_query, ''), 80)), '');
  v_esc text;
  v_limit integer := least(greatest(coalesce(p_limit, 20), 1), 50);
  v_offset integer := greatest(coalesce(p_offset, 0), 0);
begin
  -- Escape % _ and \ so the text is matched as plain text.
  if v_q is not null then
    v_esc := replace(replace(replace(v_q, '\', '\\'), '%', '\%'), '_', '\_');
  end if;

  return query
  select t.id, t.name, t.sport, t.status, t.format, t.entry_fee,
         t.prize_total, t.prize_info, t.start_date, t.end_date,
         t.poster_url, t.village_name, t.ground_name, t.area_name,
         t.division_id, t.district_id, t.upazila_id, t.union_id,
         t.village_id
    from public.search_tournaments_v t
   where t.status in ('published', 'registration_open',
                      'registration_closed', 'ongoing', 'completed')
     and (p_statuses is null or t.status = any (p_statuses))
     and (p_sports is null or lower(t.sport) = any (p_sports))
     and (v_q is null
          or t.name ilike '%' || v_esc || '%'
          or t.village_name ilike '%' || v_esc || '%'
          or t.ground_name ilike '%' || v_esc || '%'
          or t.area_name ilike '%' || v_esc || '%')
     and (p_fee is null or p_fee = 'all'
          or (p_fee = 'free' and t.entry_fee = 0)
          or (p_fee = 'paid' and t.entry_fee > 0))
     and (p_formats is null or t.format = any (p_formats))
     and (p_prize is null or p_prize = 'any'
          or (p_prize = 'available'
              and (coalesce(t.prize_total, 0) > 0
                   or nullif(btrim(coalesce(t.prize_info, '')), '') is not null))
          or (p_prize = 'none'
              and coalesce(t.prize_total, 0) = 0
              and nullif(btrim(coalesce(t.prize_info, '')), '') is null))
     and (p_min_prize is null or t.prize_total >= p_min_prize)
     and (p_max_prize is null or t.prize_total <= p_max_prize)
     and (p_start is null
          or coalesce(t.end_date, t.start_date) >= p_start)
     and (p_end is null
          or coalesce(t.start_date, t.end_date) <= p_end)
     and (p_division_id is null or t.division_id = p_division_id)
     and (p_district_id is null or t.district_id = p_district_id)
     and (p_upazila_id is null or t.upazila_id = p_upazila_id)
     and (p_union_id is null or t.union_id = p_union_id)
     and (p_village_id is null or t.village_id = p_village_id)
   order by
     case
       when v_q is null then 0
       when lower(t.name) = lower(v_q) then 0
       when t.name ilike v_esc || '%' then 1
       when t.name ilike '%' || v_esc || '%' then 2
       when t.village_name ilike v_esc || '%'
         or t.ground_name ilike v_esc || '%'
         or t.area_name ilike v_esc || '%' then 3
       else 4
     end,
     coalesce(t.start_date, t.end_date) desc nulls last,
     t.id
   limit v_limit offset v_offset;
end
$$;

revoke all on function public.search_tournaments(
  text, text[], text[], text, text[], text, numeric, numeric, date, date,
  uuid, uuid, uuid, uuid, uuid, integer, integer) from public;
grant execute on function public.search_tournaments(
  text, text[], text[], text, text[], text, numeric, numeric, date, date,
  uuid, uuid, uuid, uuid, uuid, integer, integer) to anon, authenticated;

-- 4. Team search (only when the teams table exists, Step 1.7) -----------
-- Team ground search is not offered: no team-to-ground relationship exists.

do $outer$
begin
  if to_regclass('public.teams') is null then
    raise notice 'search: public.teams does not exist yet; run this file again after Step 1.7 to create search_teams.';
    return;
  end if;

  execute $fn$
    create or replace function public.search_teams(
      p_query text default null,
      p_sports text[] default null,
      p_division_id uuid default null,
      p_district_id uuid default null,
      p_upazila_id uuid default null,
      p_union_id uuid default null,
      p_village_id uuid default null,
      p_limit integer default 20,
      p_offset integer default 0
    )
    returns table (
      id uuid,
      name text,
      sport text,
      logo_url text,
      village_name text,
      area_name text,
      division_id uuid,
      district_id uuid,
      upazila_id uuid,
      union_id uuid,
      village_id uuid
    )
    language plpgsql
    stable
    security invoker
    set search_path = public
    as $body$
    #variable_conflict use_column
    declare
      v_q text := nullif(btrim(left(coalesce(p_query, ''), 80)), '');
      v_esc text;
      v_limit integer := least(greatest(coalesce(p_limit, 20), 1), 50);
      v_offset integer := greatest(coalesce(p_offset, 0), 0);
    begin
      if v_q is not null then
        v_esc := replace(replace(replace(v_q, '\', '\\'), '%', '\%'), '_', '\_');
      end if;

      return query
      select t.id, t.name, t.sport, t.logo_url, t.village_name, t.area_name,
             t.division_id, t.district_id, t.upazila_id, t.union_id,
             t.village_id
        from public.teams t
       where (p_sports is null or lower(t.sport) = any (p_sports))
         and (v_q is null
              or t.name ilike '%' || v_esc || '%'
              or t.village_name ilike '%' || v_esc || '%'
              or t.area_name ilike '%' || v_esc || '%')
         and (p_division_id is null or t.division_id = p_division_id)
         and (p_district_id is null or t.district_id = p_district_id)
         and (p_upazila_id is null or t.upazila_id = p_upazila_id)
         and (p_union_id is null or t.union_id = p_union_id)
         and (p_village_id is null or t.village_id = p_village_id)
       order by
         case
           when v_q is null then 0
           when lower(t.name) = lower(v_q) then 0
           when t.name ilike v_esc || '%' then 1
           when t.name ilike '%' || v_esc || '%' then 2
           else 3
         end,
         lower(t.name),
         t.id
       limit v_limit offset v_offset;
    end
    $body$
  $fn$;

  execute 'revoke all on function public.search_teams(text, text[], uuid, uuid, uuid, uuid, uuid, integer, integer) from public';
  execute 'grant execute on function public.search_teams(text, text[], uuid, uuid, uuid, uuid, uuid, integer, integer) to anon, authenticated';
end
$outer$;

-- Manual checks ---------------------------------------------------------
-- select name, status from public.search_tournaments('cup');
-- select name from public.search_tournaments(p_fee => 'free');
-- select name from public.search_tournaments(p_start => '2026-12-01', p_end => '2026-12-31');
-- select name from public.search_tournaments('100%');   -- % is plain text
-- select count(*) from public.search_tournaments(p_limit => 500);  -- max 50
-- select name from public.search_teams('united');
