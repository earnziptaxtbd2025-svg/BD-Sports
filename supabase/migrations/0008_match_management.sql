-- STEP 1.9 — MATCH MANAGEMENT (additive, idempotent migration)
--
-- ASSUMED EXISTING SCHEMA (rename below if your project differs):
--   tournaments(id, organizer_id, status, start_date, end_date, sport)
--   teams(id, name, logo_url, location)
--   team_registrations(tournament_id, team_id, status)   -- status = 'approved'
--   matches (from Step 1.8)  -> only MISSING columns are added here.
-- Replace match_can_manage() with your AccessPolicy check if one exists.

begin;

create table if not exists public.matches (
  id uuid primary key default gen_random_uuid(),
  tournament_id text not null references public.tournaments(id) on delete cascade,
  match_number integer not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.matches
  add column if not exists fixture_id uuid,
  add column if not exists round_name text,
  add column if not exists group_name text,
  add column if not exists home_team_id uuid references public.teams(id),
  add column if not exists away_team_id uuid references public.teams(id),
  add column if not exists scheduled_date date,
  add column if not exists scheduled_start_time time,
  add column if not exists scheduled_end_time time,
  add column if not exists venue_name text,
  add column if not exists venue_address text,
  add column if not exists area text,
  add column if not exists district text,
  add column if not exists venue_description text,
  add column if not exists latitude double precision,
  add column if not exists longitude double precision,
  add column if not exists map_url text,
  add column if not exists referee_name text,
  add column if not exists match_status text not null default 'scheduled',
  add column if not exists is_manual boolean not null default false,
  add column if not exists created_by uuid references auth.users(id),
  add column if not exists completed_at timestamptz;

do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'matches_status_chk') then
    alter table public.matches add constraint matches_status_chk
      check (match_status in ('scheduled','ongoing','completed','cancelled'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'matches_teams_distinct_chk') then
    alter table public.matches add constraint matches_teams_distinct_chk
      check (home_team_id is null or away_team_id is null or home_team_id <> away_team_id);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'matches_lat_chk') then
    alter table public.matches add constraint matches_lat_chk
      check (latitude is null or latitude between -90 and 90);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'matches_lng_chk') then
    alter table public.matches add constraint matches_lng_chk
      check (longitude is null or longitude between -180 and 180);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'matches_time_order_chk') then
    alter table public.matches add constraint matches_time_order_chk
      check (scheduled_end_time is null or scheduled_start_time is null
             or scheduled_end_time > scheduled_start_time);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'matches_map_url_chk') then
    alter table public.matches add constraint matches_map_url_chk
      check (map_url is null or map_url ~* '^https?://[^\s]+$');
  end if;
end $$;

create unique index if not exists matches_tournament_number_uq
  on public.matches (tournament_id, match_number);
create index if not exists matches_tournament_idx on public.matches (tournament_id);
create index if not exists matches_number_idx on public.matches (match_number);
create index if not exists matches_date_idx on public.matches (scheduled_date);
create index if not exists matches_status_idx on public.matches (match_status);
create index if not exists matches_home_idx on public.matches (home_team_id);
create index if not exists matches_away_idx on public.matches (away_team_id);

-- Private referee contact: never part of the public matches row.
create table if not exists public.match_private_details (
  match_id uuid primary key references public.matches(id) on delete cascade,
  referee_contact text,
  referee_note text,
  updated_at timestamptz not null default now()
);

-- Basic final result (Football + Cricket), kept separate from live scoring (Phase 2).
create table if not exists public.match_results (
  match_id uuid primary key references public.matches(id) on delete cascade,
  sport text not null check (sport in ('football','cricket')),
  home_score integer not null check (home_score >= 0),
  away_score integer not null check (away_score >= 0),
  home_wickets integer check (home_wickets is null or home_wickets between 0 and 10),
  away_wickets integer check (away_wickets is null or away_wickets between 0 and 10),
  home_overs numeric(4,1) check (home_overs is null
    or (home_overs >= 0 and ((home_overs * 10)::int % 10) <= 5)),
  away_overs numeric(4,1) check (away_overs is null
    or (away_overs >= 0 and ((away_overs * 10)::int % 10) <= 5)),
  winner_team_id uuid references public.teams(id),
  is_draw boolean not null default false,
  summary text,
  updated_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint match_results_draw_chk check (not (is_draw and winner_team_id is not null)),
  constraint match_results_winner_chk check (is_draw or winner_team_id is not null)
);

create table if not exists public.match_reports (
  match_id uuid primary key references public.matches(id) on delete cascade,
  title text not null check (char_length(btrim(title)) between 1 and 120),
  summary text not null check (char_length(btrim(summary)) between 1 and 5000),
  notes text check (notes is null or char_length(notes) <= 5000),
  is_published boolean not null default false,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.match_history (
  id uuid primary key default gen_random_uuid(),
  match_id uuid not null references public.matches(id) on delete cascade,
  action text not null,
  detail text,
  actor_id uuid,
  created_at timestamptz not null default now()
);
create index if not exists match_history_match_idx on public.match_history (match_id, created_at desc);

-- ---------- helper functions ----------
create or replace function public.match_can_manage(p_tournament text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.tournaments t
                 where t.id = p_tournament and t.organizer_id = auth.uid());
$$;

create or replace function public.match_can_view(p_tournament text)
returns boolean language sql stable security definer set search_path = public as $$
  select public.match_can_manage(p_tournament)
      or exists (select 1 from public.tournaments t
                 where t.id = p_tournament and t.status <> 'draft');
$$;

create or replace function public.match_next_number(p_tournament text)
returns integer language plpgsql security definer set search_path = public as $$
declare n integer;
begin
  perform pg_advisory_xact_lock(hashtext(p_tournament::text));
  select coalesce(max(match_number), 0) + 1 into n from public.matches where tournament_id = p_tournament;
  return n;
end $$;

-- ---------- triggers ----------
create or replace function public.matches_before_write()
returns trigger language plpgsql security definer set search_path = public as $$
declare t uuid;
begin
  if tg_op = 'UPDATE' then new.updated_at := now(); end if;

  if tg_op = 'INSERT' or new.home_team_id is distinct from old.home_team_id
     or new.away_team_id is distinct from old.away_team_id then
    foreach t in array array[new.home_team_id, new.away_team_id] loop
      if t is not null and not exists (
        select 1 from public.team_registrations r
        where r.tournament_id = new.tournament_id and r.team_id = t and r.status = 'approved') then
        raise exception 'TEAM_NOT_APPROVED' using errcode = 'P0001';
      end if;
    end loop;
  end if;

  if new.match_status = 'completed' and (tg_op = 'INSERT' or old.match_status <> 'completed') then
    if tg_op = 'INSERT' or not exists (select 1 from public.match_results where match_id = new.id) then
      raise exception 'RESULT_REQUIRED' using errcode = 'P0001';
    end if;
    new.completed_at := now();
  elsif new.match_status <> 'completed' then
    new.completed_at := null;
  end if;
  return new;
end $$;

drop trigger if exists matches_before_write_trg on public.matches;
create trigger matches_before_write_trg before insert or update on public.matches
  for each row execute function public.matches_before_write();

create or replace function public.match_touch()
returns trigger language plpgsql as $$
begin
  if tg_op = 'UPDATE' then new.updated_at := now(); end if;
  return new;
end $$;

drop trigger if exists match_results_touch_trg on public.match_results;
create trigger match_results_touch_trg before update on public.match_results
  for each row execute function public.match_touch();
drop trigger if exists match_reports_touch_trg on public.match_reports;
create trigger match_reports_touch_trg before update on public.match_reports
  for each row execute function public.match_touch();
drop trigger if exists match_private_touch_trg on public.match_private_details;
create trigger match_private_touch_trg before update on public.match_private_details
  for each row execute function public.match_touch();

create or replace function public.matches_log_history()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    insert into public.match_history(match_id, action, detail, actor_id)
    values (new.id, 'created', case when new.is_manual then 'manual' else 'fixture' end, auth.uid());
    return null;
  end if;
  if new.match_status is distinct from old.match_status then
    insert into public.match_history(match_id, action, detail, actor_id)
    values (new.id, 'status', old.match_status || ' -> ' || new.match_status, auth.uid());
  end if;
  if (new.scheduled_date, new.scheduled_start_time, new.scheduled_end_time)
     is distinct from (old.scheduled_date, old.scheduled_start_time, old.scheduled_end_time) then
    insert into public.match_history(match_id, action, detail, actor_id)
    values (new.id, 'schedule', null, auth.uid());
  end if;
  if (new.venue_name, new.venue_address, new.map_url, new.latitude, new.longitude)
     is distinct from (old.venue_name, old.venue_address, old.map_url, old.latitude, old.longitude) then
    insert into public.match_history(match_id, action, detail, actor_id)
    values (new.id, 'venue', null, auth.uid());
  end if;
  if (new.home_team_id, new.away_team_id) is distinct from (old.home_team_id, old.away_team_id) then
    insert into public.match_history(match_id, action, detail, actor_id)
    values (new.id, 'teams', null, auth.uid());
  end if;
  if new.referee_name is distinct from old.referee_name then
    insert into public.match_history(match_id, action, detail, actor_id)
    values (new.id, 'referee', null, auth.uid());
  end if;
  return null;
end $$;

drop trigger if exists matches_history_trg on public.matches;
create trigger matches_history_trg after insert or update on public.matches
  for each row execute function public.matches_log_history();

create or replace function public.match_child_history()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.match_history(match_id, action, detail, actor_id)
  values (new.match_id, tg_argv[0], case when tg_op = 'INSERT' then 'created' else 'updated' end, auth.uid());
  return null;
end $$;

drop trigger if exists match_results_history_trg on public.match_results;
create trigger match_results_history_trg after insert or update on public.match_results
  for each row execute function public.match_child_history('result');
drop trigger if exists match_reports_history_trg on public.match_reports;
create trigger match_reports_history_trg after insert or update on public.match_reports
  for each row execute function public.match_child_history('report');

-- Idempotent manual match creation (client supplies id; number re-assigned on collision).
create or replace function public.create_manual_match(p jsonb)
returns uuid language plpgsql as $$
declare
  v_id uuid := (p->>'id')::uuid;
  v_tid text := (p->>'tournament_id');
  v_num integer := nullif(p->>'match_number', '')::integer;
begin
  if exists (select 1 from public.matches where id = v_id) then return v_id; end if;
  if not public.match_can_manage(v_tid) then
    raise exception 'NOT_AUTHORIZED' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtext(v_tid::text));
  if v_num is null or exists (select 1 from public.matches where tournament_id = v_tid and match_number = v_num) then
    v_num := public.match_next_number(v_tid);
  end if;
  insert into public.matches (id, tournament_id, match_number, round_name, group_name, home_team_id,
      away_team_id, scheduled_date, scheduled_start_time, scheduled_end_time, venue_name, venue_address,
      area, district, venue_description, latitude, longitude, map_url, referee_name, is_manual, created_by)
  values (v_id, v_tid, v_num, p->>'round_name', p->>'group_name',
      nullif(p->>'home_team_id','')::uuid, nullif(p->>'away_team_id','')::uuid,
      nullif(p->>'scheduled_date','')::date, nullif(p->>'scheduled_start_time','')::time,
      nullif(p->>'scheduled_end_time','')::time, p->>'venue_name', p->>'venue_address',
      p->>'area', p->>'district', p->>'venue_description',
      nullif(p->>'latitude','')::double precision, nullif(p->>'longitude','')::double precision,
      p->>'map_url', p->>'referee_name', true, auth.uid());
  if coalesce(p->>'referee_contact','') <> '' or coalesce(p->>'referee_note','') <> '' then
    insert into public.match_private_details(match_id, referee_contact, referee_note)
    values (v_id, p->>'referee_contact', p->>'referee_note');
  end if;
  return v_id;
end $$;

-- ---------- Row Level Security ----------
alter table public.matches enable row level security;
alter table public.match_private_details enable row level security;
alter table public.match_results enable row level security;
alter table public.match_reports enable row level security;
alter table public.match_history enable row level security;

drop policy if exists matches_select_s19 on public.matches;
create policy matches_select_s19 on public.matches for select
  using (public.match_can_view(tournament_id));
drop policy if exists matches_insert_s19 on public.matches;
create policy matches_insert_s19 on public.matches for insert
  with check (public.match_can_manage(tournament_id));
drop policy if exists matches_update_s19 on public.matches;
create policy matches_update_s19 on public.matches for update
  using (public.match_can_manage(tournament_id))
  with check (public.match_can_manage(tournament_id));

drop policy if exists match_private_all_s19 on public.match_private_details;
create policy match_private_all_s19 on public.match_private_details for all
  using (exists (select 1 from public.matches m where m.id = match_id and public.match_can_manage(m.tournament_id)))
  with check (exists (select 1 from public.matches m where m.id = match_id and public.match_can_manage(m.tournament_id)));

drop policy if exists match_results_select_s19 on public.match_results;
create policy match_results_select_s19 on public.match_results for select
  using (exists (select 1 from public.matches m where m.id = match_id and public.match_can_view(m.tournament_id)));
drop policy if exists match_results_write_s19 on public.match_results;
create policy match_results_write_s19 on public.match_results for all
  using (exists (select 1 from public.matches m where m.id = match_id and public.match_can_manage(m.tournament_id)))
  with check (exists (select 1 from public.matches m where m.id = match_id and public.match_can_manage(m.tournament_id)));

drop policy if exists match_reports_select_s19 on public.match_reports;
create policy match_reports_select_s19 on public.match_reports for select
  using (exists (select 1 from public.matches m where m.id = match_id
         and (public.match_can_manage(m.tournament_id)
              or (is_published and public.match_can_view(m.tournament_id)))));
drop policy if exists match_reports_write_s19 on public.match_reports;
create policy match_reports_write_s19 on public.match_reports for all
  using (exists (select 1 from public.matches m where m.id = match_id and public.match_can_manage(m.tournament_id)))
  with check (exists (select 1 from public.matches m where m.id = match_id and public.match_can_manage(m.tournament_id)));

drop policy if exists match_history_select_s19 on public.match_history;
create policy match_history_select_s19 on public.match_history for select
  using (exists (select 1 from public.matches m where m.id = match_id and public.match_can_manage(m.tournament_id)));

commit;
