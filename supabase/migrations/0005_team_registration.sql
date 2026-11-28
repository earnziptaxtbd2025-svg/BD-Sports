-- 0005_team_registration.sql
-- Step 1.7: teams, players, tournament registrations, history, public views,
-- rules in functions, image buckets. Safe to run more than once.
-- Replaces the stub functions of 0003 (registered_team_count, tournament_start_check).
-- Error codes: 42501 not allowed, 22023 invalid data or illegal step,
-- 23505 duplicate, 55000 registration closed, P0001 other rule.

-- 1. Tournament columns ----------------------------------------------------
alter table public.tournaments add column if not exists title text;
alter table public.tournaments add column if not exists sport text;
alter table public.tournaments add column if not exists registration_fee integer default 0;
alter table public.tournaments add column if not exists min_players integer;
alter table public.tournaments add column if not exists max_players integer;

-- 2. Tables ----------------------------------------------------------------
create table if not exists public.teams (
  id uuid primary key,
  owner_id uuid not null references auth.users (id) on delete cascade,
  name text not null check (char_length(name) between 3 and 40),
  sport text not null check (sport in ('football', 'cricket')),
  logo_path text,
  description text check (char_length(description) <= 200),
  division text,
  district_code text,
  area jsonb,
  contact_phone text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index if not exists teams_owner_name_uq
  on public.teams (owner_id, lower(btrim(name)));

create table if not exists public.team_players (
  id uuid primary key,
  team_id uuid not null references public.teams (id) on delete cascade,
  full_name text not null check (char_length(full_name) between 2 and 60),
  jersey_number integer not null check (jersey_number between 0 and 99),
  position text not null,
  photo_path text,
  is_captain boolean not null default false,
  sort_order integer not null default 0,
  unique (team_id, jersey_number)
);
create unique index if not exists team_players_one_captain
  on public.team_players (team_id) where is_captain;

create table if not exists public.tournament_registrations (
  id uuid primary key,
  tournament_id text not null references public.tournaments (id) on delete cascade,
  team_id uuid not null references public.teams (id),
  applicant_id uuid not null references auth.users (id),
  team_name text not null,
  logo_path text,
  area jsonb,
  contact_phone text,
  description text check (char_length(description) <= 200),
  captain_name text,
  show_player_photos boolean not null default false,
  status text not null check (status in
    ('pending', 'approved', 'rejected', 'waitlisted', 'withdrawn')),
  rejection_reason text check (char_length(rejection_reason) <= 300),
  decided_by uuid,
  decided_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index if not exists registrations_one_active_per_team
  on public.tournament_registrations (tournament_id, team_id)
  where status in ('pending', 'waitlisted', 'approved');
create unique index if not exists registrations_unique_name
  on public.tournament_registrations (tournament_id, lower(btrim(team_name)))
  where status in ('pending', 'waitlisted', 'approved');
create index if not exists registrations_applicant_idx
  on public.tournament_registrations (applicant_id);

create table if not exists public.registration_players (
  id uuid primary key,
  registration_id uuid not null
    references public.tournament_registrations (id) on delete cascade,
  full_name text not null check (char_length(full_name) between 2 and 60),
  jersey_number integer not null check (jersey_number between 0 and 99),
  position text not null,
  photo_path text,
  is_captain boolean not null default false,
  sort_order integer not null default 0,
  unique (registration_id, jersey_number)
);

create table if not exists public.registration_history (
  id uuid primary key default gen_random_uuid(),
  registration_id uuid not null
    references public.tournament_registrations (id) on delete cascade,
  event text not null check (event in ('submitted', 'approved', 'rejected',
    'waitlisted', 'withdrawn', 'players_changed', 'team_changed')),
  by_user uuid,
  reason text,
  change_id uuid unique,
  created_at timestamptz not null default now()
);
create index if not exists registration_history_reg_idx
  on public.registration_history (registration_id, created_at desc);

-- 3. updated_at triggers -----------------------------------------------------
create or replace function public.reg_touch() returns trigger
language plpgsql as $$
begin
  new.updated_at := now();
  return new;
end $$;
drop trigger if exists teams_touch on public.teams;
create trigger teams_touch before update on public.teams
  for each row execute function public.reg_touch();
drop trigger if exists registrations_touch on public.tournament_registrations;
create trigger registrations_touch before update on public.tournament_registrations
  for each row execute function public.reg_touch();

-- 4. Helpers -------------------------------------------------------------------
create or replace function public.reg_uid() returns uuid
language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_susp boolean;
begin
  if v_uid is null then
    raise exception 'sign in required' using errcode = '42501';
  end if;
  select is_suspended into v_susp from public.profiles where id = v_uid;
  if not found or coalesce(v_susp, true) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  return v_uid;
end $$;

create or replace function public.reg_is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profiles p
    where p.id = auth.uid() and not p.is_suspended
      and p.account_role in ('moderator', 'super_admin'));
$$;

create or replace function public.reg_clean(t text) returns text
language sql immutable as $$
  select btrim(regexp_replace(regexp_replace(coalesce(t, ''), '[[:cntrl:]]', ' ', 'g'), '\s+', ' ', 'g'));
$$;

-- Own pictures only: the path must start with the user's id.
create or replace function public.reg_own_path(p text, u uuid) returns text
language sql immutable as $$
  select case when p like u::text || '/%' then p end;
$$;

create or replace function public.reg_check_name(p_name text) returns void
language plpgsql immutable as $$
begin
  if char_length(p_name) < 3 or char_length(p_name) > 40 or p_name !~ '[[:alpha:]]' then
    raise exception 'team name needs 3 to 40 characters with letters' using errcode = '22023';
  end if;
end $$;

-- Player rules: 25 max, jersey 0-99 unique, one captain, positions per sport.
create or replace function public.reg_check_players(
  p_players jsonb, p_sport text, p_min integer, p_max integer) returns void
language plpgsql immutable as $$
declare n integer; v jsonb; jerseys integer[] := '{}'; j integer; captains integer := 0;
begin
  if p_players is null then p_players := '[]'::jsonb; end if;
  if jsonb_typeof(p_players) <> 'array' then
    raise exception 'players must be a list' using errcode = '22023';
  end if;
  n := jsonb_array_length(p_players);
  if n > 25 or n > coalesce(p_max, 25) then
    raise exception 'too many players' using errcode = '22023';
  end if;
  if n < coalesce(p_min, 0) then
    raise exception 'too few players' using errcode = '22023';
  end if;
  for v in select * from jsonb_array_elements(p_players) loop
    if char_length(public.reg_clean(v->>'full_name')) not between 2 and 60 then
      raise exception 'invalid player name' using errcode = '22023';
    end if;
    j := (v->>'jersey_number')::integer;
    if j is null or j < 0 or j > 99 or j = any (jerseys) then
      raise exception 'invalid or repeated jersey number' using errcode = '22023';
    end if;
    jerseys := jerseys || j;
    if not ((p_sport = 'football' and (v->>'position') in ('GK', 'DF', 'MF', 'FW'))
         or (p_sport = 'cricket' and (v->>'position') in ('BAT', 'BOWL', 'ALL', 'WK'))) then
      raise exception 'invalid position' using errcode = '22023';
    end if;
    if coalesce((v->>'is_captain')::boolean, false) then captains := captains + 1; end if;
  end loop;
  if n > 0 and captains <> 1 then
    raise exception 'exactly one captain is needed' using errcode = '22023';
  end if;
end $$;

-- 5. Row level security --------------------------------------------------------
alter table public.teams enable row level security;
alter table public.team_players enable row level security;
alter table public.tournament_registrations enable row level security;
alter table public.registration_players enable row level security;
alter table public.registration_history enable row level security;

revoke all on public.teams, public.team_players, public.tournament_registrations,
  public.registration_players, public.registration_history from anon;
grant select, insert, update, delete on public.teams, public.team_players to authenticated;
grant select on public.tournament_registrations, public.registration_players,
  public.registration_history to authenticated;
revoke insert, update, delete on public.tournament_registrations,
  public.registration_players, public.registration_history from authenticated;

drop policy if exists teams_owner_all on public.teams;
create policy teams_owner_all on public.teams for all to authenticated
  using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));

drop policy if exists team_players_owner_all on public.team_players;
create policy team_players_owner_all on public.team_players for all to authenticated
  using (exists (select 1 from public.teams t
    where t.id = team_players.team_id and t.owner_id = (select auth.uid())))
  with check (exists (select 1 from public.teams t
    where t.id = team_players.team_id and t.owner_id = (select auth.uid())));

create or replace function public.reg_can_read(p_registration_id uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.tournament_registrations r
    where r.id = p_registration_id
      and (r.applicant_id = auth.uid()
           or public.reg_is_admin()
           or exists (select 1 from public.tournaments t
                      where t.id = r.tournament_id and t.organizer_id = auth.uid())));
$$;

drop policy if exists registrations_select on public.tournament_registrations;
create policy registrations_select on public.tournament_registrations
  for select to authenticated using (public.reg_can_read(id));
drop policy if exists registration_players_select on public.registration_players;
create policy registration_players_select on public.registration_players
  for select to authenticated using (public.reg_can_read(registration_id));
drop policy if exists registration_history_select on public.registration_history;
create policy registration_history_select on public.registration_history
  for select to authenticated using (public.reg_can_read(registration_id));

-- 6. Public views (no phone numbers, no applicant ids) ---------------------------
create or replace view public.registered_teams_public as
  select r.id as registration_id, r.tournament_id, r.team_id, r.team_name,
         r.logo_path, r.area, r.captain_name,
         (select count(*) from public.registration_players rp
           where rp.registration_id = r.id)::integer as player_count,
         r.decided_at as approved_at
    from public.tournament_registrations r
   where r.status = 'approved';

create or replace view public.registered_players_public as
  select rp.registration_id, rp.id as player_id, rp.full_name, rp.jersey_number,
         rp.position,
         case when r.show_player_photos then rp.photo_path else null end as photo_path,
         rp.is_captain
    from public.registration_players rp
    join public.tournament_registrations r on r.id = rp.registration_id
   where r.status = 'approved';

create or replace view public.teams_public as
  select t.id, t.name, t.sport, t.logo_path, t.description, t.area
    from public.teams t
   where exists (select 1 from public.tournament_registrations r
                  where r.team_id = t.id and r.status = 'approved');

create or replace view public.team_players_public as
  select tp.team_id, tp.id, tp.full_name, tp.jersey_number, tp.position,
         case when exists (select 1 from public.tournament_registrations r
                            where r.team_id = tp.team_id and r.status = 'approved'
                              and r.show_player_photos)
              then tp.photo_path else null end as photo_path,
         tp.is_captain
    from public.team_players tp
   where exists (select 1 from public.tournament_registrations r
                  where r.team_id = tp.team_id and r.status = 'approved');

grant select on public.registered_teams_public, public.registered_players_public,
  public.teams_public, public.team_players_public to anon, authenticated;

-- 7. Functions ---------------------------------------------------------------------
-- Step 1.4 stubs are replaced here.
create or replace function public.registered_team_count(p_tournament_id text)
returns integer language sql stable security definer set search_path = public as $$
  select count(*)::integer from public.tournament_registrations
   where tournament_id = p_tournament_id and status = 'approved';
$$;

create or replace function public.tournament_start_check(p_tournament_id text)
returns text language sql stable security definer set search_path = public as $$
  select case when public.registered_team_count(p_tournament_id) < 2
              then 'At least 2 approved teams are needed.' end;
$$;

-- One place for the "may the team change its players" rule (Step 1B.8 extends it).
create or replace function public.can_edit_registration(p_registration_id uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.tournament_registrations r
      join public.tournaments t on t.id = r.tournament_id
     where r.id = p_registration_id
       and r.status in ('pending', 'waitlisted', 'approved')
       and t.status not in ('ongoing', 'completed', 'cancelled'));
$$;

create or replace function public.upsert_team(p_team jsonb, p_players jsonb)
returns uuid language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := public.reg_uid();
  v_id uuid := (p_team->>'id')::uuid;
  v_name text := public.reg_clean(p_team->>'name');
  v_sport text := p_team->>'sport';
  v_desc text := nullif(public.reg_clean(p_team->>'description'), '');
  v_phone text := nullif(p_team->>'contact_phone', '');
  v_exists boolean; v_owner uuid; v_p jsonb; v_i integer := 0;
begin
  if v_id is null then raise exception 'team id missing' using errcode = '22023'; end if;
  perform public.reg_check_name(v_name);
  if v_sport not in ('football', 'cricket') then
    raise exception 'invalid sport' using errcode = '22023';
  end if;
  if v_desc is not null and char_length(v_desc) > 200 then
    raise exception 'about text too long' using errcode = '22023';
  end if;
  if v_phone is not null and v_phone !~ '^\+8801[3-9][0-9]{8}$' then
    raise exception 'invalid phone' using errcode = '22023';
  end if;
  perform public.reg_check_players(p_players, v_sport, 0, 25);
  select true, owner_id into v_exists, v_owner from public.teams where id = v_id;
  if v_exists and v_owner <> v_uid then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if not coalesce(v_exists, false)
     and (select count(*) from public.teams where owner_id = v_uid) >= 5 then
    raise exception 'at most 5 teams' using errcode = 'P0001';
  end if;
  begin
    insert into public.teams (id, owner_id, name, sport, logo_path, description,
        division, district_code, area, contact_phone)
    values (v_id, v_uid, v_name, v_sport, public.reg_own_path(p_team->>'logo_path', v_uid),
        v_desc, p_team->>'division', p_team->>'district_code', p_team->'area', v_phone)
    on conflict (id) do update set name = excluded.name, sport = excluded.sport,
        logo_path = coalesce(excluded.logo_path, public.teams.logo_path),
        description = excluded.description, division = excluded.division,
        district_code = excluded.district_code, area = excluded.area,
        contact_phone = excluded.contact_phone;
  exception when unique_violation then
    raise exception 'you already have a team with this name' using errcode = '23505';
  end;
  delete from public.team_players where team_id = v_id;
  for v_p in select * from jsonb_array_elements(coalesce(p_players, '[]'::jsonb)) loop
    insert into public.team_players (id, team_id, full_name, jersey_number, position,
        photo_path, is_captain, sort_order)
    values ((v_p->>'id')::uuid, v_id, public.reg_clean(v_p->>'full_name'),
        (v_p->>'jersey_number')::integer, v_p->>'position',
        public.reg_own_path(v_p->>'photo_path', v_uid),
        coalesce((v_p->>'is_captain')::boolean, false), v_i);
    v_i := v_i + 1;
  end loop;
  return v_id;
end $$;

create or replace function public.submit_registration(
  p_registration_id uuid, p_tournament_id text, p_team_id uuid, p_team jsonb,
  p_players jsonb, p_show_photos boolean, p_change_id uuid)
returns text language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := public.reg_uid();
  v_t public.tournaments%rowtype;
  v_team public.teams%rowtype;
  v_name text := public.reg_clean(p_team->>'name');
  v_status text; v_existing text; v_p jsonb; v_i integer := 0; v_captain text;
  v_desc text := nullif(public.reg_clean(p_team->>'description'), '');
  v_phone text := p_team->>'contact_phone';
begin
  select status into v_existing from public.tournament_registrations
   where id = p_registration_id and applicant_id = v_uid;
  if found then return v_existing; end if;      -- same request twice
  select * into v_t from public.tournaments where id = p_tournament_id for update;
  if not found then raise exception 'tournament not found' using errcode = '22023'; end if;
  if v_t.status <> 'registration_open'
     or (v_t.registration_deadline is not null and v_t.registration_deadline <= now()) then
    raise exception 'registration is closed' using errcode = '55000';
  end if;
  select * into v_team from public.teams where id = p_team_id and owner_id = v_uid;
  if not found then raise exception 'not allowed' using errcode = '42501'; end if;
  if v_t.sport is not null and v_t.sport <> v_team.sport then
    raise exception 'wrong sport' using errcode = '22023';
  end if;
  perform public.reg_check_name(v_name);
  if v_phone is null or v_phone !~ '^\+8801[3-9][0-9]{8}$' then
    raise exception 'invalid phone' using errcode = '22023';
  end if;
  if public.reg_own_path(p_team->>'logo_path', v_uid) is null and v_team.logo_path is null then
    raise exception 'team logo is required' using errcode = '22023';
  end if;
  perform public.reg_check_players(p_players, v_team.sport,
    coalesce(v_t.min_players, 1), coalesce(v_t.max_players, 25));
  if exists (select 1 from public.tournament_registrations
              where tournament_id = p_tournament_id and team_id = p_team_id
                and status in ('pending', 'waitlisted', 'approved')) then
    raise exception 'team already registered' using errcode = '23505';
  end if;
  if exists (select 1 from public.tournament_registrations
              where tournament_id = p_tournament_id
                and lower(btrim(team_name)) = lower(v_name)
                and status in ('pending', 'waitlisted', 'approved')) then
    raise exception 'team name already used in this tournament' using errcode = '23505';
  end if;
  if (select count(*) from public.tournament_registrations
       where applicant_id = v_uid and status in ('pending', 'waitlisted', 'approved')) >= 10 then
    raise exception 'too many open registrations' using errcode = 'P0001';
  end if;
  v_status := case when v_t.team_limit is not null
                    and public.registered_team_count(p_tournament_id) >= v_t.team_limit
                   then 'waitlisted' else 'pending' end;
  select public.reg_clean(e->>'full_name') into v_captain
    from jsonb_array_elements(p_players) e
   where coalesce((e->>'is_captain')::boolean, false) limit 1;
  insert into public.tournament_registrations (id, tournament_id, team_id, applicant_id,
      team_name, logo_path, area, contact_phone, description, captain_name,
      show_player_photos, status)
  values (p_registration_id, p_tournament_id, p_team_id, v_uid, v_name,
      coalesce(public.reg_own_path(p_team->>'logo_path', v_uid), v_team.logo_path),
      p_team->'area', v_phone, v_desc, v_captain, coalesce(p_show_photos, false), v_status);
  for v_p in select * from jsonb_array_elements(p_players) loop
    insert into public.registration_players (id, registration_id, full_name, jersey_number,
        position, photo_path, is_captain, sort_order)
    values ((v_p->>'id')::uuid, p_registration_id, public.reg_clean(v_p->>'full_name'),
        (v_p->>'jersey_number')::integer, v_p->>'position',
        public.reg_own_path(v_p->>'photo_path', v_uid),
        coalesce((v_p->>'is_captain')::boolean, false), v_i);
    v_i := v_i + 1;
  end loop;
  insert into public.registration_history (registration_id, event, by_user, change_id)
  values (p_registration_id, 'submitted', v_uid, p_change_id);
  return v_status;
end $$;

create or replace function public.update_registration_players(
  p_registration_id uuid, p_players jsonb, p_show_photos boolean, p_team jsonb,
  p_change_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := public.reg_uid();
  v_r public.tournament_registrations%rowtype;
  v_t public.tournaments%rowtype;
  v_sport text; v_p jsonb; v_i integer := 0; v_before jsonb; v_after jsonb;
  v_desc text := nullif(public.reg_clean(p_team->>'description'), '');
  v_event text;
begin
  if p_change_id is not null
     and exists (select 1 from public.registration_history where change_id = p_change_id) then
    return;                                       -- same request twice
  end if;
  select * into v_r from public.tournament_registrations where id = p_registration_id for update;
  if not found or v_r.applicant_id <> v_uid then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if not public.can_edit_registration(p_registration_id) then
    raise exception 'players cannot be changed now' using errcode = '55000';
  end if;
  select * into v_t from public.tournaments where id = v_r.tournament_id;
  select sport into v_sport from public.teams where id = v_r.team_id;
  if v_desc is not null and char_length(v_desc) > 200 then
    raise exception 'about text too long' using errcode = '22023';
  end if;
  perform public.reg_check_players(p_players, v_sport,
    coalesce(v_t.min_players, 1), coalesce(v_t.max_players, 25));
  select coalesce(jsonb_agg(jsonb_build_array(full_name, jersey_number, position, is_captain)
         order by sort_order), '[]'::jsonb) into v_before
    from public.registration_players where registration_id = p_registration_id;
  delete from public.registration_players where registration_id = p_registration_id;
  for v_p in select * from jsonb_array_elements(p_players) loop
    insert into public.registration_players (id, registration_id, full_name, jersey_number,
        position, photo_path, is_captain, sort_order)
    values ((v_p->>'id')::uuid, p_registration_id, public.reg_clean(v_p->>'full_name'),
        (v_p->>'jersey_number')::integer, v_p->>'position',
        public.reg_own_path(v_p->>'photo_path', v_uid),
        coalesce((v_p->>'is_captain')::boolean, false), v_i);
    v_i := v_i + 1;
  end loop;
  select coalesce(jsonb_agg(jsonb_build_array(full_name, jersey_number, position, is_captain)
         order by sort_order), '[]'::jsonb) into v_after
    from public.registration_players where registration_id = p_registration_id;
  v_event := case when v_before = v_after and v_desc is distinct from v_r.description
                  then 'team_changed' else 'players_changed' end;
  update public.tournament_registrations
     set show_player_photos = coalesce(p_show_photos, show_player_photos),
         description = v_desc,
         captain_name = (select full_name from public.registration_players
                          where registration_id = p_registration_id and is_captain limit 1)
   where id = p_registration_id;
  insert into public.registration_history (registration_id, event, by_user, change_id)
  values (p_registration_id, v_event, v_uid, p_change_id);
end $$;

create or replace function public.withdraw_registration(
  p_registration_id uuid, p_change_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_uid uuid := public.reg_uid(); v_r public.tournament_registrations%rowtype;
begin
  if p_change_id is not null
     and exists (select 1 from public.registration_history where change_id = p_change_id) then
    return;
  end if;
  select * into v_r from public.tournament_registrations where id = p_registration_id for update;
  if not found or v_r.applicant_id <> v_uid then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  if v_r.status not in ('pending', 'waitlisted', 'approved') then
    raise exception 'illegal step' using errcode = '22023';
  end if;
  update public.tournament_registrations set status = 'withdrawn' where id = p_registration_id;
  insert into public.registration_history (registration_id, event, by_user, change_id)
  values (p_registration_id, 'withdrawn', v_uid, p_change_id);
end $$;

create or replace function public.decide_registration(
  p_registration_id uuid, p_decision text, p_reason text, p_change_id uuid)
returns text language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := public.reg_uid();
  v_r public.tournament_registrations%rowtype;
  v_t public.tournaments%rowtype;
  v_new text; v_reason text := nullif(public.reg_clean(p_reason), '');
begin
  if p_change_id is not null
     and exists (select 1 from public.registration_history where change_id = p_change_id) then
    return (select status from public.tournament_registrations where id = p_registration_id);
  end if;
  select * into v_r from public.tournament_registrations where id = p_registration_id;
  if not found then raise exception 'not found' using errcode = '22023'; end if;
  select * into v_t from public.tournaments where id = v_r.tournament_id for update;
  if not (v_t.organizer_id = v_uid or public.reg_is_admin()) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  select * into v_r from public.tournament_registrations
   where id = p_registration_id for update;
  v_new := case
    when p_decision = 'approve' and v_r.status in ('pending', 'waitlisted') then 'approved'
    when p_decision = 'reject' and v_r.status in ('pending', 'waitlisted', 'approved') then 'rejected'
    when p_decision = 'waitlist' and v_r.status = 'pending' then 'waitlisted'
    else null end;
  if v_new is null then raise exception 'illegal step' using errcode = '22023'; end if;
  if v_new = 'rejected' and coalesce(char_length(v_reason), 0) < 10 then
    raise exception 'a reason of at least 10 letters is needed' using errcode = '22023';
  end if;
  if v_new = 'approved' and v_t.team_limit is not null
     and public.registered_team_count(v_t.id) >= v_t.team_limit then
    raise exception 'all places are taken' using errcode = 'P0001';
  end if;
  update public.tournament_registrations
     set status = v_new, decided_by = v_uid, decided_at = now(),
         rejection_reason = case when v_new = 'rejected' then left(v_reason, 300) end
   where id = p_registration_id;
  insert into public.registration_history (registration_id, event, by_user, reason, change_id)
  values (p_registration_id, v_new, v_uid,
          case when v_new = 'rejected' then left(v_reason, 300) end, p_change_id);
  return v_new;
end $$;

do $$
declare f text;
begin
  foreach f in array array[
    'upsert_team(jsonb, jsonb)',
    'submit_registration(uuid, uuid, uuid, jsonb, jsonb, boolean, uuid)',
    'update_registration_players(uuid, jsonb, boolean, jsonb, uuid)',
    'withdraw_registration(uuid, uuid)',
    'decide_registration(uuid, text, text, uuid)'] loop
    execute format('revoke all on function public.%s from public', f);
    execute format('revoke all on function public.%s from anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
revoke all on function public.reg_uid() from public, anon;
grant execute on function public.reg_is_admin() to authenticated;
grant execute on function public.can_edit_registration(uuid) to authenticated;
grant execute on function public.reg_can_read(uuid) to authenticated;
revoke all on function public.registered_team_count(uuid) from public;
revoke all on function public.tournament_start_check(uuid) from public;

-- 8. Storage buckets (public read, write only in own folder) ----------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('team-logos', 'team-logos', true, 524288, array['image/jpeg', 'image/png']),
       ('player-photos', 'player-photos', true, 262144, array['image/jpeg', 'image/png'])
on conflict (id) do update set public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

do $$
declare b text;
begin
  foreach b in array array['team-logos', 'player-photos'] loop
    execute format('drop policy if exists %I on storage.objects', b || '_read');
    execute format('create policy %I on storage.objects for select using (bucket_id = %L)',
      b || '_read', b);
    execute format('drop policy if exists %I on storage.objects', b || '_insert');
    execute format('create policy %I on storage.objects for insert to authenticated with check (bucket_id = %L and (storage.foldername(name))[1] = (select auth.uid())::text)',
      b || '_insert', b);
    execute format('drop policy if exists %I on storage.objects', b || '_update');
    execute format('create policy %I on storage.objects for update to authenticated using (bucket_id = %L and (storage.foldername(name))[1] = (select auth.uid())::text)',
      b || '_update', b);
    execute format('drop policy if exists %I on storage.objects', b || '_delete');
    execute format('create policy %I on storage.objects for delete to authenticated using (bucket_id = %L and (storage.foldername(name))[1] = (select auth.uid())::text)',
      b || '_delete', b);
  end loop;
end $$;

-- Manual checks -----------------------------------------------------------------------
-- Impersonate: set local role authenticated;
--   select set_config('request.jwt.claim.sub', '<user uuid>', true);
-- T = a tournament in status registration_open with team_limit 1, <team> = your team.
-- 1. Duplicate name: submit two teams with the same name -> 23505.
-- 2. Full tournament -> waiting list: with 1 approved team, a new
--    submit_registration returns 'waitlisted'.
-- 3. Approve without a free place: decide_registration(<id>, 'approve', null, gen_random_uuid())
--    -> P0001 'all places are taken'.
-- 4. Reject without reason: decide_registration(<id>, 'reject', 'short', gen_random_uuid())
--    -> 22023.
-- 5. Edit after ongoing: update tournaments set status = 'ongoing' (use
--    change_tournament_status), then update_registration_players(...) -> 55000.
-- 6. Same change id twice: call withdraw_registration(<id>, '1111...') twice; the
--    second call does nothing; select count(*) from registration_history
--    where change_id = '1111...' returns 1.
-- 7. A stranger reading a registration: as another user,
--    select * from tournament_registrations; returns 0 rows.
-- 8. Anonymous reading: set local role anon; select * from tournament_registrations;
--    -> permission denied; select * from registered_teams_public; works and has
--    no phone or applicant columns.
