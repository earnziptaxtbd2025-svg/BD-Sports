-- 0004_tournament_status.sql
-- Step 1.4: tournament status life cycle. Run after 0001, 0002 and
-- 0003_tournaments.sql. Safe to run more than once.

-- 1. Tables ------------------------------------------------------------

alter table public.tournaments alter column status set default 'draft';
alter table public.tournaments
  add column if not exists status_changed_at timestamptz not null default now();
alter table public.tournaments
  add column if not exists registration_opens_at timestamptz;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'tournaments_status_check'
      and conrelid = 'public.tournaments'::regclass
  ) then
    alter table public.tournaments
      add constraint tournaments_status_check
      check (status in (
        'draft', 'pending_approval', 'published', 'registration_open',
        'registration_closed', 'ongoing', 'completed', 'cancelled'
      ));
  end if;
end
$$;

create table if not exists public.tournament_status_history (
  id uuid primary key default gen_random_uuid(),
  tournament_id text not null
    references public.tournaments (id) on delete cascade,
  from_status text not null,
  to_status text not null,
  changed_by uuid references auth.users (id),
  reason text check (char_length(reason) <= 300),
  change_id text unique,
  created_at timestamptz not null default now()
);

create index if not exists tournament_status_history_tournament_idx
  on public.tournament_status_history (tournament_id, created_at desc);

-- 2. Helper: moderator or super admin ----------------------------------

create or replace function public.status_is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid()
      and p.account_role in ('moderator', 'super_admin')
      and not p.is_suspended
  );
$$;

revoke all on function public.status_is_admin() from public;
grant execute on function public.status_is_admin() to anon, authenticated;

-- 3. Row level security ------------------------------------------------

alter table public.tournaments enable row level security;
alter table public.tournament_status_history enable row level security;

grant select on public.tournaments to anon, authenticated;
grant select on public.tournament_status_history to authenticated;
revoke insert, update, delete on public.tournament_status_history
  from anon, authenticated;

drop policy if exists tournaments_status_select_public on public.tournaments;
create policy tournaments_status_select_public
  on public.tournaments for select
  to anon, authenticated
  using (status in (
    'published', 'registration_open', 'registration_closed',
    'ongoing', 'completed', 'cancelled'
  ));

drop policy if exists tournaments_status_select_private on public.tournaments;
create policy tournaments_status_select_private
  on public.tournaments for select
  to authenticated
  using (organizer_id = (select auth.uid()) or public.status_is_admin());

drop policy if exists tournament_status_history_select
  on public.tournament_status_history;
create policy tournament_status_history_select
  on public.tournament_status_history for select
  to authenticated
  using (
    public.status_is_admin()
    or exists (
      select 1 from public.tournaments t
      where t.id = tournament_status_history.tournament_id
        and t.organizer_id = (select auth.uid())
    )
  );

-- 4. Guard: status only changes through the functions below ------------

create or replace function public.tournaments_guard_status()
returns trigger
language plpgsql
as $$
begin
  if new.status is distinct from old.status
     and coalesce(current_setting('app.status_change', true), 'off') <> 'on'
  then
    raise exception 'status can only be changed by change_tournament_status'
      using errcode = '42501';
  end if;
  return new;
end
$$;

drop trigger if exists tournaments_guard_status on public.tournaments;
create trigger tournaments_guard_status
  before update on public.tournaments
  for each row execute function public.tournaments_guard_status();

-- 5. Placeholders for later steps --------------------------------------

-- Steps 1.7 and 1.8 will replace this (at least 2 approved teams,
-- fixtures exist). Null means the check passes.
create or replace function public.tournament_start_check(p_tournament_id text)
returns text
language sql
stable
as $$
  select null::text;
$$;

-- Step 1.7 will replace this with a real count of approved teams.
create or replace function public.registered_team_count(p_tournament_id text)
returns integer
language sql
stable
as $$
  select 0;
$$;

revoke all on function public.tournament_start_check(text) from public;
revoke all on function public.registered_team_count(text) from public;

-- 6. The only way for a client to change a status ----------------------

create or replace function public.change_tournament_status(
  p_tournament_id text,
  p_to text,
  p_reason text,
  p_change_id text
)
returns text
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_suspended boolean;
  v_role text;
  v_t public.tournaments%rowtype;
  v_from text;
  v_is_org boolean;
  v_is_admin boolean;
  v_allowed boolean := false;
  v_needs_reason boolean := false;
  v_legal boolean;
  v_check text;
  v_reason text;
begin
  if v_uid is null then
    raise exception 'sign in required' using errcode = '42501';
  end if;

  select is_suspended, account_role
    into v_suspended, v_role
    from public.profiles
   where id = v_uid;
  if not found or coalesce(v_suspended, true) then
    raise exception 'not allowed' using errcode = '42501';
  end if;

  if p_to is null or p_to not in (
    'draft', 'pending_approval', 'published', 'registration_open',
    'registration_closed', 'ongoing', 'completed', 'cancelled'
  ) then
    raise exception 'illegal transition' using errcode = '22023';
  end if;

  select * into v_t
    from public.tournaments
   where id = p_tournament_id
   for update;
  if not found then
    raise exception 'not allowed' using errcode = '42501';
  end if;

  -- Same change id twice: change nothing, return the current status.
  if p_change_id is not null and exists (
    select 1 from public.tournament_status_history h
    where h.change_id = p_change_id
      and h.tournament_id = p_tournament_id
  ) then
    return v_t.status;
  end if;

  v_from := v_t.status;
  v_is_org := v_t.organizer_id = v_uid;
  v_is_admin := v_role in ('moderator', 'super_admin');

  if not (v_is_org or v_is_admin) then
    raise exception 'not allowed' using errcode = '42501';
  end if;

  v_legal := (v_from, p_to) in (
    ('draft', 'pending_approval'),
    ('pending_approval', 'draft'),
    ('pending_approval', 'published'),
    ('published', 'registration_open'),
    ('registration_open', 'registration_closed'),
    ('registration_closed', 'registration_open'),
    ('registration_closed', 'ongoing'),
    ('ongoing', 'completed')
  ) or (
    p_to = 'cancelled' and v_from in (
      'draft', 'pending_approval', 'published', 'registration_open',
      'registration_closed', 'ongoing'
    )
  );
  if not v_legal then
    raise exception 'illegal transition' using errcode = '22023';
  end if;

  if p_to = 'cancelled' then
    v_allowed := v_is_org or v_is_admin;
    v_needs_reason := true;
  elsif v_from = 'pending_approval' and p_to = 'draft' then
    if v_is_org then
      v_allowed := true;
      v_needs_reason := false;
    elsif v_is_admin then
      v_allowed := true;
      v_needs_reason := true;
    end if;
  elsif v_from = 'pending_approval' and p_to = 'published' then
    v_allowed := v_is_admin;
  else
    v_allowed := v_is_org;
  end if;

  if not v_allowed then
    raise exception 'not allowed' using errcode = '42501';
  end if;

  -- Same cleaning as the app: no control characters, single spaces.
  v_reason := nullif(btrim(regexp_replace(
    regexp_replace(coalesce(p_reason, ''), '[[:cntrl:]]', ' ', 'g'),
    '\s+', ' ', 'g'
  )), '');
  v_reason := left(v_reason, 300);

  if v_needs_reason and coalesce(char_length(v_reason), 0) < 10 then
    raise exception 'reason required' using errcode = '22004';
  end if;

  if p_to = 'ongoing' then
    v_check := public.tournament_start_check(p_tournament_id);
    if v_check is not null then
      raise exception '%', v_check using errcode = 'P0001';
    end if;
  end if;

  perform set_config('app.status_change', 'on', true);
  update public.tournaments
     set status = p_to,
         status_changed_at = now()
   where id = p_tournament_id;
  perform set_config('app.status_change', 'off', true);

  insert into public.tournament_status_history
    (tournament_id, from_status, to_status, changed_by, reason, change_id)
  values (
    p_tournament_id,
    v_from,
    p_to,
    v_uid,
    case when char_length(v_reason) >= 10 then v_reason end,
    p_change_id
  );

  return p_to;
end
$$;

revoke all on function public.change_tournament_status(text, text, text, text)
  from public;
revoke all on function public.change_tournament_status(text, text, text, text)
  from anon;
grant execute on function public.change_tournament_status(text, text, text, text)
  to authenticated;

-- 7. Automatic changes by date and team limit --------------------------

create or replace function public.apply_scheduled_status_changes()
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  r record;
begin
  perform set_config('app.status_change', 'on', true);

  for r in
    select id from public.tournaments
     where status = 'published'
       and registration_opens_at is not null
       and registration_opens_at <= now()
     for update skip locked
  loop
    update public.tournaments
       set status = 'registration_open', status_changed_at = now()
     where id = r.id;
    insert into public.tournament_status_history
      (tournament_id, from_status, to_status, changed_by, reason)
    values (r.id, 'published', 'registration_open', null, 'Automatic');
  end loop;

  for r in
    select id from public.tournaments
     where status = 'registration_open'
       and (
         (registration_deadline is not null
          and registration_deadline < (now() at time zone 'Asia/Dhaka')::date)
         or public.registered_team_count(id) >= max_teams
       )
     for update skip locked
  loop
    update public.tournaments
       set status = 'registration_closed', status_changed_at = now()
     where id = r.id;
    insert into public.tournament_status_history
      (tournament_id, from_status, to_status, changed_by, reason)
    values (r.id, 'registration_open', 'registration_closed', null, 'Automatic');
  end loop;

  perform set_config('app.status_change', 'off', true);
end
$$;

revoke all on function public.apply_scheduled_status_changes() from public;
revoke all on function public.apply_scheduled_status_changes() from anon;
revoke all on function public.apply_scheduled_status_changes() from authenticated;

-- Schedule every 5 minutes when pg_cron exists.
-- Without pg_cron: Supabase dashboard > Database > Extensions > enable
-- "pg_cron", then run:
--   select cron.schedule('apply_scheduled_status_changes', '*/5 * * * *',
--     'select public.apply_scheduled_status_changes();');
-- (or call the function from a scheduled Edge Function with the service role).
do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    if not exists (
      select 1 from cron.job where jobname = 'apply_scheduled_status_changes'
    ) then
      perform cron.schedule(
        'apply_scheduled_status_changes',
        '*/5 * * * *',
        'select public.apply_scheduled_status_changes();'
      );
    end if;
  else
    raise notice 'pg_cron is not installed: schedule the function by hand.';
  end if;
end
$$;

-- Manual checks ---------------------------------------------------------
-- Run in the SQL editor after impersonating a user, for example:
--   set local role authenticated;
--   select set_config('request.jwt.claim.sub', '<user uuid>', true);
-- Use a draft tournament <T> (8-letter id) owned by that user.
--
-- 1. Illegal jump (draft -> ongoing): expect error 22023.
--    select public.change_tournament_status('<T>', 'ongoing', null,
--      gen_random_uuid()::text);
--
-- 2. Missing reason (draft -> cancelled with a short reason): expect 22004.
--    select public.change_tournament_status('<T>', 'cancelled', 'short',
--      gen_random_uuid()::text);
--
-- 3. Double send of the same change id: the second call returns the same
--    status and adds no second history row.
--    select public.change_tournament_status('<T>', 'pending_approval', null,
--      'test-change-1');
--    select public.change_tournament_status('<T>', 'pending_approval', null,
--      'test-change-1');
--    select count(*) from public.tournament_status_history
--     where change_id = 'test-change-1';  -- 1
--
-- 4. Direct update of status: expect error 42501.
--    update public.tournaments set status = 'published' where id = '<T>';
--
-- 5. Organizer approving own tournament as a plain member (pending ->
--    published): expect 42501.
--    select public.change_tournament_status('<T>', 'published', null,
--      gen_random_uuid()::text);
--
-- 6. Admin sends back without reason (pending -> draft): expect 22004.
--    Use a moderator who is not the organizer.
--    select public.change_tournament_status('<T>', 'draft', null,
--      gen_random_uuid()::text);
--
-- 7. Scheduler: set registration_opens_at in the past on a published
--    tournament as the owner, then run
--    select public.apply_scheduled_status_changes();
--    and check that the status is registration_open with reason 'Automatic'.
