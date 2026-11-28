-- =====================================================================
-- STEP 1.8 - FIXTURE GENERATOR
-- Safe to run more than once. Rename the file to your next migration number.
--
-- ADAPT BEFORE APPLYING. The project's schema could not be inspected, so
-- every dependency on existing tables is isolated in the five helper
-- functions in section 2 (and the three table names they read):
--   public.tournaments(id text, organizer_id uuid, status text)   [0003 schema]
--   public.team_registrations(tournament_id text, team_id uuid, status text)
--   public.teams(id uuid, name text, logo_path text)
--   public.profiles(id uuid, is_suspended boolean)
-- Change only those helpers to use your real AccessPolicy / role tables.
-- =====================================================================

-- Step 1.7 keeps registrations in tournament_registrations; Steps 1.8 and 1.9 read them
-- through this name.
create or replace view public.team_registrations with (security_invoker = true) as
select tournament_id, team_id, status from public.tournament_registrations;

-- 1. Tables ----------------------------------------------------------------

create table if not exists public.tournament_fixtures (
  id uuid primary key,
  tournament_id text not null references public.tournaments(id) on delete cascade,
  created_by uuid not null,
  format text not null check (format in
    ('knockout','league','group_stage','group_knockout','double_elimination')),
  status text not null check (status in ('draft','confirmed','superseded')),
  version integer not null check (version >= 1),
  configuration jsonb not null default '{}'::jsonb,
  total_teams integer not null check (total_teams >= 0),
  total_matches integer not null check (total_matches >= 0),
  total_rounds integer not null check (total_rounds >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (tournament_id, version)
);

-- At most one active (confirmed) fixture per tournament; old versions stay.
create unique index if not exists tournament_fixtures_one_confirmed
  on public.tournament_fixtures (tournament_id) where status = 'confirmed';

create table if not exists public.fixture_groups (
  id text primary key,
  fixture_id uuid not null references public.tournament_fixtures(id) on delete cascade,
  name text not null,
  group_order integer not null check (group_order >= 1),
  configuration jsonb not null default '{}'::jsonb,
  unique (fixture_id, group_order)
);

create table if not exists public.fixture_teams (
  id uuid primary key default gen_random_uuid(),
  fixture_id uuid not null references public.tournament_fixtures(id) on delete cascade,
  team_id uuid not null,
  team_name_snapshot text not null,
  logo_path_snapshot text,
  seed integer not null check (seed >= 1),
  group_id text references public.fixture_groups(id) on delete cascade,
  position integer not null check (position >= 0),
  unique (fixture_id, team_id)
);

create table if not exists public.fixture_rounds (
  id text primary key,
  fixture_id uuid not null references public.tournament_fixtures(id) on delete cascade,
  name text not null,
  round_number integer not null check (round_number >= 1),
  stage text not null check (stage in
    ('league','group','knockout','winners','losers','grand_final')),
  round_order integer not null check (round_order >= 0),
  unique (fixture_id, round_number)
);

create table if not exists public.fixture_matches (
  id text primary key,
  fixture_id uuid not null references public.tournament_fixtures(id) on delete cascade,
  round_id text not null references public.fixture_rounds(id) on delete cascade,
  match_number integer not null check (match_number >= 1),
  team_a_id uuid,
  team_b_id uuid,
  team_a_source jsonb not null,
  team_b_source jsonb not null,
  winner_next_match_id text references public.fixture_matches(id)
    deferrable initially deferred,
  loser_next_match_id text references public.fixture_matches(id)
    deferrable initially deferred,
  group_id text references public.fixture_groups(id) on delete cascade,
  bracket_type text not null check (bracket_type in
    ('none','knockout','winners','losers','grand_final','reset_final')),
  match_order integer not null check (match_order >= 0),
  unique (fixture_id, match_number),
  check (team_a_id is null or team_b_id is null or team_a_id <> team_b_id)
);

-- Idempotency: the client's outbox operation id. A retry never duplicates.
create table if not exists public.fixture_operations (
  operation_id uuid primary key,
  user_id uuid not null,
  fixture_id uuid not null references public.tournament_fixtures(id) on delete cascade,
  kind text not null check (kind in ('confirm','replace')),
  created_at timestamptz not null default now()
);

create index if not exists fixture_teams_fixture_idx on public.fixture_teams (fixture_id);
create index if not exists fixture_rounds_fixture_idx on public.fixture_rounds (fixture_id, round_order);
create index if not exists fixture_matches_fixture_idx on public.fixture_matches (fixture_id, match_number);
create index if not exists fixture_matches_round_idx on public.fixture_matches (round_id);
create index if not exists fixture_groups_fixture_idx on public.fixture_groups (fixture_id);
create index if not exists tournament_fixtures_tournament_idx
  on public.tournament_fixtures (tournament_id, version desc);

-- updated_at trigger
create or replace function public.fixture_touch_updated_at()
returns trigger language plpgsql set search_path = pg_catalog as $$
begin
  new.updated_at := now();
  return new;
end $$;

drop trigger if exists trg_tournament_fixtures_touch on public.tournament_fixtures;
create trigger trg_tournament_fixtures_touch
  before update on public.tournament_fixtures
  for each row execute function public.fixture_touch_updated_at();

-- 2. Permission helpers (ADAPT THESE to the project's AccessPolicy) -----------

create or replace function public.fixture_is_active_user()
returns boolean language sql stable security definer
set search_path = public, pg_temp as $$
  select auth.uid() is not null
     and not coalesce((select p.is_suspended from public.profiles p
                        where p.id = auth.uid()), false);
$$;

create or replace function public.fixture_can_manage(p_tournament text)
returns boolean language sql stable security definer
set search_path = public, pg_temp as $$
  select public.fixture_is_active_user()
     and exists (select 1 from public.tournaments t
                  where t.id = p_tournament and t.organizer_id = auth.uid());
$$;

create or replace function public.fixture_can_view(p_tournament text)
returns boolean language sql stable security definer
set search_path = public, pg_temp as $$
  select public.fixture_can_manage(p_tournament)
      or exists (select 1 from public.tournaments t
                  where t.id = p_tournament and t.status in ('published','registration_open','registration_closed','ongoing','completed'));
$$;

create or replace function public.fixture_approved_team_ids(p_tournament text)
returns uuid[] language sql stable security definer
set search_path = public, pg_temp as $$
  select coalesce(array_agg(distinct r.team_id), '{}'::uuid[])
    from public.team_registrations r
   where r.tournament_id = p_tournament and r.status = 'approved';
$$;

-- Managers see every version; everyone else only the confirmed fixture of a
-- tournament they may see.
create or replace function public.fixture_row_visible(p_fixture uuid)
returns boolean language sql stable security definer
set search_path = public, pg_temp as $$
  select exists (
    select 1 from public.tournament_fixtures f
     where f.id = p_fixture
       and (public.fixture_can_manage(f.tournament_id)
            or (f.status = 'confirmed' and public.fixture_can_view(f.tournament_id))));
$$;

-- 3. RLS: read through policies, write ONLY through the RPCs below ----------

alter table public.tournament_fixtures enable row level security;
alter table public.fixture_groups enable row level security;
alter table public.fixture_teams enable row level security;
alter table public.fixture_rounds enable row level security;
alter table public.fixture_matches enable row level security;
alter table public.fixture_operations enable row level security;

drop policy if exists fixtures_select on public.tournament_fixtures;
create policy fixtures_select on public.tournament_fixtures for select
  using (public.fixture_row_visible(id));
drop policy if exists fixture_groups_select on public.fixture_groups;
create policy fixture_groups_select on public.fixture_groups for select
  using (public.fixture_row_visible(fixture_id));
drop policy if exists fixture_teams_select on public.fixture_teams;
create policy fixture_teams_select on public.fixture_teams for select
  using (public.fixture_row_visible(fixture_id));
drop policy if exists fixture_rounds_select on public.fixture_rounds;
create policy fixture_rounds_select on public.fixture_rounds for select
  using (public.fixture_row_visible(fixture_id));
drop policy if exists fixture_matches_select on public.fixture_matches;
create policy fixture_matches_select on public.fixture_matches for select
  using (public.fixture_row_visible(fixture_id));
-- fixture_operations: no policy = invisible to clients.

revoke all on public.tournament_fixtures, public.fixture_groups,
  public.fixture_teams, public.fixture_rounds, public.fixture_matches,
  public.fixture_operations from anon, authenticated, public;
grant select on public.tournament_fixtures, public.fixture_groups,
  public.fixture_teams, public.fixture_rounds, public.fixture_matches
  to anon, authenticated;

-- 4. Pure validation (no table access) -----------------------------------------

-- Mirrors FixtureRules.checkConfiguration. Returns {"ok": bool, "errors": [...]}
create or replace function public.validate_fixture_configuration(
  p_format text, p_team_count integer, p_config jsonb)
returns jsonb language plpgsql immutable set search_path = pg_catalog as $$
declare
  errs text[] := '{}';
  groups integer := nullif(p_config->>'groupCount', '')::integer;
  quals integer := nullif(p_config->>'qualifiersPerGroup', '')::integer;
  smallest integer;
  slots integer;
begin
  if p_format not in ('knockout','league','group_stage','group_knockout','double_elimination') then
    return jsonb_build_object('ok', false, 'errors', jsonb_build_array('invalidFixture'));
  end if;
  if p_format in ('knockout','double_elimination') then
    if p_team_count < 8 then errs := array_append(errs, 'notEnoughApprovedTeams'::text);
    elsif p_team_count not in (8,16,32) then errs := array_append(errs, 'invalidTeamCount'::text); end if;
  elsif p_format = 'league' then
    if p_team_count < 3 then errs := array_append(errs, 'notEnoughApprovedTeams'::text);
    elsif p_team_count > 64 then errs := array_append(errs, 'invalidTeamCount'::text); end if;
  else
    if p_team_count < 4 then errs := array_append(errs, 'notEnoughApprovedTeams'::text);
    elsif p_team_count > 64 then errs := array_append(errs, 'invalidTeamCount'::text);
    elsif groups is null or groups < 2 or groups > 26 then errs := array_append(errs, 'invalidGroupConfig'::text);
    else
      smallest := p_team_count / groups;
      if smallest < 2 then errs := array_append(errs, 'invalidGroupConfig'::text);
      elsif p_format = 'group_knockout' then
        if quals is null or quals < 1 or quals >= smallest then
          errs := array_append(errs, 'invalidQualification'::text);
        else
          slots := groups * quals;
          if slots < 2 or slots > 64 or (slots & (slots - 1)) <> 0 then
            errs := array_append(errs, 'invalidKnockoutSlots'::text);
          end if;
        end if;
      end if;
    end if;
  end if;
  return jsonb_build_object('ok', coalesce(array_length(errs, 1), 0) = 0,
                            'errors', to_jsonb(errs));
end $$;

create or replace function public.fixture_payload_matches(p jsonb)
returns table (rid text, id text, num integer, a text, b text, sa jsonb,
               sb jsonb, wn text, ln text, g text, bt text)
language sql immutable set search_path = pg_catalog as $$
  select r->>'id', m->>'id', (m->>'matchNumber')::integer, m->>'teamAId',
         m->>'teamBId', m->'teamASource', m->'teamBSource',
         m->>'winnerNextMatchId', m->>'loserNextMatchId', m->>'groupId',
         m->>'bracketType'
    from jsonb_array_elements(coalesce(p->'rounds', '[]'::jsonb)) r,
         jsonb_array_elements(coalesce(r->'matches', '[]'::jsonb)) m;
$$;

-- Mirrors FixtureValidator. Returns the list of problem codes (empty = valid).
create or replace function public.fixture_validate_structure(p jsonb)
returns text[] language plpgsql immutable set search_path = pg_catalog, public as $$
declare
  errs text[] := '{}';
  fx jsonb := p->'fixture';
  cfg jsonb := fx->'configuration';
  fmt text := fx->>'format';
  team_ids text[];
  n integer;
  cycles integer := case when cfg->>'roundRobin' = 'double' then 2 else 1 end;
  m_count integer; m_distinct integer; m_min integer; m_max integer;
  expected integer;
  groups_n integer := coalesce(jsonb_array_length(p->'groups'), 0);
  quals integer := coalesce(nullif(cfg->>'qualifiersPerGroup', '')::integer, 0);
  reset boolean := coalesce((cfg->>'enableResetFinal')::boolean, false);
begin
  select coalesce(array_agg(t->>'teamId'), '{}') into team_ids
    from jsonb_array_elements(coalesce(p->'teams', '[]'::jsonb)) t;
  n := coalesce(array_length(team_ids, 1), 0);
  if n <> (select count(distinct x) from unnest(team_ids) x) then
    errs := array_append(errs, 'duplicateTeam'::text);
  end if;
  if n <> coalesce((fx->>'totalTeams')::integer, -1) or cfg->>'format' is distinct from fmt then
    errs := array_append(errs, 'invalidFixture'::text);
  end if;

  select count(*), count(distinct num), min(num), max(num)
    into m_count, m_distinct, m_min, m_max from public.fixture_payload_matches(p);
  if m_count <> coalesce((fx->>'totalMatches')::integer, -1)
     or m_count <> m_distinct or m_count = 0 or m_min <> 1 or m_max <> m_count
     or m_count <> (select count(distinct id) from public.fixture_payload_matches(p)) then
    errs := array_append(errs, 'invalidFixture'::text);
  end if;

  if exists (select 1 from public.fixture_payload_matches(p) m
              where (m.a is not null and m.a <> all (team_ids))
                 or (m.b is not null and m.b <> all (team_ids))
                 or (m.a is not null and m.a = m.b)) then
    errs := array_append(errs, 'unknownTeam'::text);
  end if;

  -- Every pointer has a matching source on a LATER match, and vice versa.
  if exists (select 1 from public.fixture_payload_matches(p) m
              where (m.wn is not null and not exists (
                       select 1 from public.fixture_payload_matches(p) t
                        where t.id = m.wn and t.num > m.num and
                          ((t.sa->>'type' = 'winner_of' and t.sa->>'matchId' = m.id) or
                           (t.sb->>'type' = 'winner_of' and t.sb->>'matchId' = m.id))))
                 or (m.ln is not null and not exists (
                       select 1 from public.fixture_payload_matches(p) t
                        where t.id = m.ln and t.num > m.num and
                          ((t.sa->>'type' = 'loser_of' and t.sa->>'matchId' = m.id) or
                           (t.sb->>'type' = 'loser_of' and t.sb->>'matchId' = m.id))))
                 or (m.sa->>'type' in ('winner_of','loser_of') and not exists (
                       select 1 from public.fixture_payload_matches(p) s
                        where s.id = m.sa->>'matchId' and s.num < m.num and
                          ((m.sa->>'type' = 'winner_of' and s.wn = m.id) or
                           (m.sa->>'type' = 'loser_of' and s.ln = m.id))))
                 or (m.sb->>'type' in ('winner_of','loser_of') and not exists (
                       select 1 from public.fixture_payload_matches(p) s
                        where s.id = m.sb->>'matchId' and s.num < m.num and
                          ((m.sb->>'type' = 'winner_of' and s.wn = m.id) or
                           (m.sb->>'type' = 'loser_of' and s.ln = m.id))))) then
    errs := array_append(errs, 'invalidBracketLink'::text);
  end if;

  -- A team may appear at most once per round.
  if exists (select 1 from (
        select rid, a as t from public.fixture_payload_matches(p) where a is not null
        union all
        select rid, b from public.fixture_payload_matches(p) where b is not null) u
      group by rid, t having count(*) > 1) then
    errs := array_append(errs, 'roundTeamConflict'::text);
  end if;

  -- Groups: a partition of the teams, none empty.
  if fmt in ('group_stage','group_knockout') then
    if exists (select 1 from jsonb_array_elements(p->'groups') g
                where jsonb_array_length(g->'teamIds') < 2) then
      errs := array_append(errs, 'emptyGroup'::text);
    end if;
    if (select count(*) from jsonb_array_elements(p->'groups') g,
               jsonb_array_elements_text(g->'teamIds') x) <> n
       or (select count(distinct x) from jsonb_array_elements(p->'groups') g,
               jsonb_array_elements_text(g->'teamIds') x) <> n
       or exists (select 1 from jsonb_array_elements(p->'groups') g,
               jsonb_array_elements_text(g->'teamIds') x where x <> all (team_ids)) then
      errs := array_append(errs, 'teamInMultipleGroups'::text);
    end if;
  elsif groups_n > 0 then
    errs := array_append(errs, 'invalidGroupConfig'::text);
  end if;

  expected := case fmt
    when 'knockout' then n - 1
    when 'double_elimination' then 2 * n - 2 + case when reset then 1 else 0 end
    when 'league' then n * (n - 1) / 2 * cycles
    else coalesce((select sum(jsonb_array_length(g->'teamIds') *
                              (jsonb_array_length(g->'teamIds') - 1) / 2 * cycles)
                     from jsonb_array_elements(p->'groups') g), 0)
         + case when fmt = 'group_knockout' then groups_n * quals - 1 else 0 end
  end;
  if m_count is distinct from expected then
    errs := array_append(errs, 'matchCountMismatch'::text);
  end if;
  return errs;
end $$;

-- 5. Write path ----------------------------------------------------------------

create or replace function public.load_fixture(
  p_tournament_id text, p_version integer default null)
returns jsonb language sql stable set search_path = public, pg_temp as $$
  select jsonb_build_object(
    'fixture', jsonb_build_object(
      'id', f.id, 'tournamentId', f.tournament_id, 'format', f.format,
      'status', f.status, 'totalTeams', f.total_teams,
      'totalMatches', f.total_matches, 'totalRounds', f.total_rounds,
      'version', f.version, 'configuration', f.configuration,
      'createdBy', f.created_by, 'createdAt', f.created_at,
      'updatedAt', f.updated_at),
    'teams', coalesce((select jsonb_agg(jsonb_build_object(
        'teamId', t.team_id, 'teamName', t.team_name_snapshot,
        'logoPath', t.logo_path_snapshot, 'seed', t.seed,
        'groupId', t.group_id, 'position', t.position)
        order by t.seed) from public.fixture_teams t where t.fixture_id = f.id), '[]'),
    'groups', coalesce((select jsonb_agg(jsonb_build_object(
        'id', g.id, 'name', g.name, 'groupOrder', g.group_order,
        'teamIds', coalesce((select jsonb_agg(t.team_id order by t.position)
                               from public.fixture_teams t where t.group_id = g.id), '[]'))
        order by g.group_order) from public.fixture_groups g
        where g.fixture_id = f.id), '[]'),
    'rounds', coalesce((select jsonb_agg(jsonb_build_object(
        'id', r.id, 'fixtureId', r.fixture_id, 'name', r.name,
        'roundNumber', r.round_number, 'stage', r.stage, 'byeTeamIds', '[]'::jsonb,
        'matches', coalesce((select jsonb_agg(jsonb_build_object(
            'id', m.id, 'fixtureId', m.fixture_id, 'roundId', m.round_id,
            'matchNumber', m.match_number, 'teamAId', m.team_a_id,
            'teamBId', m.team_b_id, 'teamASource', m.team_a_source,
            'teamBSource', m.team_b_source,
            'winnerNextMatchId', m.winner_next_match_id,
            'loserNextMatchId', m.loser_next_match_id, 'groupId', m.group_id,
            'bracketType', m.bracket_type, 'matchOrder', m.match_order)
            order by m.match_order) from public.fixture_matches m
            where m.round_id = r.id), '[]'))
        order by r.round_order) from public.fixture_rounds r
        where r.fixture_id = f.id), '[]'))
  from public.tournament_fixtures f
  where f.tournament_id = p_tournament_id
    and ((p_version is null and f.status = 'confirmed') or f.version = p_version)
  order by f.version desc
  limit 1;
$$;

create or replace function public.fixture_write(
  p_operation_id uuid, p_payload jsonb, p_replace boolean)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_fx jsonb := p_payload->'fixture';
  v_fixture uuid;
  v_tournament text;
  v_format text;
  v_existing public.tournament_fixtures%rowtype;
  v_had_existing boolean;
  v_prior record;
  v_version integer;
  v_team_ids uuid[];
  v_check jsonb;
  v_errors text[];
begin
  if v_uid is null or not public.fixture_is_active_user() then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  -- Retry of an operation we already applied: return the stored result.
  select * into v_prior from public.fixture_operations where operation_id = p_operation_id;
  if found then
    if v_prior.user_id <> v_uid then
      raise exception 'unauthorized' using errcode = '42501';
    end if;
    return (select public.load_fixture(f.tournament_id, f.version) ||
                   jsonb_build_object('replayed', true)
              from public.tournament_fixtures f where f.id = v_prior.fixture_id);
  end if;

  begin
    v_fixture := (v_fx->>'id')::uuid;
    v_tournament := (v_fx->>'tournamentId');
  exception when others then
    raise exception 'invalid_fixture' using errcode = '22023';
  end;
  v_format := v_fx->>'format';

  -- Serialises concurrent writers for one tournament (also proves it exists).
  perform 1 from public.tournaments t where t.id = v_tournament for update;
  if not found then
    raise exception 'tournament_not_found' using errcode = 'P0002';
  end if;
  if not public.fixture_can_manage(v_tournament) then
    raise exception 'unauthorized' using errcode = '42501';
  end if;

  select array_agg((t->>'teamId')::uuid) into v_team_ids
    from jsonb_array_elements(coalesce(p_payload->'teams', '[]'::jsonb)) t;
  v_team_ids := coalesce(v_team_ids, '{}');

  v_check := public.validate_fixture_configuration(
    v_format, coalesce(array_length(v_team_ids, 1), 0), v_fx->'configuration');
  if not (v_check->>'ok')::boolean then
    raise exception 'invalid_configuration: %', v_check->>'errors' using errcode = '22023';
  end if;
  v_errors := public.fixture_validate_structure(p_payload);
  if array_length(v_errors, 1) > 0 then
    raise exception 'invalid_fixture: %', array_to_string(v_errors, ',') using errcode = '22023';
  end if;

  -- The server independently verifies every team is approved for THIS tournament.
  if exists (select 1 from unnest(v_team_ids) x
              where x <> all (public.fixture_approved_team_ids(v_tournament))) then
    raise exception 'team_not_approved' using errcode = '22023';
  end if;

  select * into v_existing from public.tournament_fixtures
   where tournament_id = v_tournament and status = 'confirmed' for update;
  v_had_existing := found;
  if v_had_existing and not p_replace then
    raise exception 'existing_fixture' using errcode = 'P0001';
  end if;
  select coalesce(max(version), 0) + 1 into v_version
    from public.tournament_fixtures where tournament_id = v_tournament;
  if v_had_existing then
    update public.tournament_fixtures set status = 'superseded' where id = v_existing.id;
  end if;

  insert into public.tournament_fixtures (id, tournament_id, created_by, format,
      status, version, configuration, total_teams, total_matches, total_rounds)
  values (v_fixture, v_tournament, v_uid, v_format, 'confirmed', v_version,
      v_fx->'configuration', (v_fx->>'totalTeams')::integer,
      (v_fx->>'totalMatches')::integer, (v_fx->>'totalRounds')::integer);

  insert into public.fixture_groups (id, fixture_id, name, group_order)
  select g->>'id', v_fixture, left(g->>'name', 40), (g->>'groupOrder')::integer
    from jsonb_array_elements(coalesce(p_payload->'groups', '[]'::jsonb)) g;

  insert into public.fixture_teams (fixture_id, team_id, team_name_snapshot,
      logo_path_snapshot, seed, group_id, position)
  select v_fixture, (t->>'teamId')::uuid,
         left(coalesce((select tm.name from public.teams tm
                         where tm.id = (t->>'teamId')::uuid), t->>'teamName'), 120),
         (select tm.logo_path from public.teams tm where tm.id = (t->>'teamId')::uuid),
         (t->>'seed')::integer, t->>'groupId', (t->>'position')::integer
    from jsonb_array_elements(p_payload->'teams') t;

  insert into public.fixture_rounds (id, fixture_id, name, round_number, stage, round_order)
  select r->>'id', v_fixture, left(r->>'name', 60), (r->>'roundNumber')::integer,
         r->>'stage', (r->>'roundNumber')::integer
    from jsonb_array_elements(p_payload->'rounds') r;

  insert into public.fixture_matches (id, fixture_id, round_id, match_number,
      team_a_id, team_b_id, team_a_source, team_b_source, winner_next_match_id,
      loser_next_match_id, group_id, bracket_type, match_order)
  select m->>'id', v_fixture, r->>'id', (m->>'matchNumber')::integer,
         (m->>'teamAId')::uuid, (m->>'teamBId')::uuid, m->'teamASource',
         m->'teamBSource', m->>'winnerNextMatchId', m->>'loserNextMatchId',
         m->>'groupId', m->>'bracketType', (m->>'matchOrder')::integer
    from jsonb_array_elements(p_payload->'rounds') r,
         jsonb_array_elements(r->'matches') m;

  insert into public.fixture_operations (operation_id, user_id, fixture_id, kind)
  values (p_operation_id, v_uid, v_fixture, case when p_replace then 'replace' else 'confirm' end);

  return public.load_fixture(v_tournament, v_version);
end $$;

create or replace function public.confirm_fixture(p_operation_id uuid, p_payload jsonb)
returns jsonb language sql security definer set search_path = public, pg_temp as $$
  select public.fixture_write(p_operation_id, p_payload, false);
$$;

create or replace function public.replace_fixture(p_operation_id uuid, p_payload jsonb)
returns jsonb language sql security definer set search_path = public, pg_temp as $$
  select public.fixture_write(p_operation_id, p_payload, true);
$$;

-- 6. Execution permissions ----------------------------------------------------

revoke all on function public.fixture_write(uuid, jsonb, boolean) from public, anon, authenticated;
revoke all on function public.confirm_fixture(uuid, jsonb) from public, anon;
revoke all on function public.replace_fixture(uuid, jsonb) from public, anon;
revoke all on function public.load_fixture(uuid, integer) from public;
revoke all on function public.validate_fixture_configuration(text, integer, jsonb) from public;
revoke all on function public.fixture_validate_structure(jsonb) from public, anon, authenticated;
revoke all on function public.fixture_payload_matches(jsonb) from public, anon, authenticated;
revoke all on function public.fixture_approved_team_ids(uuid) from public, anon, authenticated;
revoke all on function public.fixture_is_active_user() from public;
revoke all on function public.fixture_can_manage(uuid) from public;
revoke all on function public.fixture_can_view(uuid) from public;
revoke all on function public.fixture_row_visible(uuid) from public;

grant execute on function public.confirm_fixture(uuid, jsonb) to authenticated;
grant execute on function public.replace_fixture(uuid, jsonb) to authenticated;
grant execute on function public.load_fixture(uuid, integer) to anon, authenticated;
grant execute on function public.validate_fixture_configuration(text, integer, jsonb) to authenticated;
-- Needed by the RLS policies.
grant execute on function public.fixture_is_active_user() to anon, authenticated;
grant execute on function public.fixture_can_manage(uuid) to anon, authenticated;
grant execute on function public.fixture_can_view(uuid) to anon, authenticated;
grant execute on function public.fixture_row_visible(uuid) to anon, authenticated;
