-- =====================================================================
-- Step 1.3: tournaments (the Create Tournament form saves here).
-- Run this once in Supabase: SQL Editor > New query > paste all > Run.
-- Run 0001 and 0002 first. Safe to run again: every statement checks if it
-- already exists.
-- =====================================================================

-- ---- Table ----------------------------------------------------------
-- Words inside a value are joined with an underscore (pending_approval).
create table if not exists public.tournaments (
  id                    text primary key
                          check (id ~ '^[2-9a-hj-km-np-z]{8}$'),
  organizer_id          uuid not null references auth.users (id) on delete cascade,
  name                  text not null check (char_length(name) between 3 and 80),
  sport                 text not null check (sport in ('football', 'cricket')),
  description           text not null default '' check (char_length(description) <= 500),
  status                text not null default 'pending_approval'
                          check (status in (
                            'draft', 'pending_approval', 'published',
                            'registration_open', 'registration_closed',
                            'ongoing', 'completed', 'cancelled')),
  start_date            date not null,
  end_date              date not null,
  registration_deadline date,
  max_teams             integer not null check (max_teams between 2 and 128),
  format                text not null
                          check (format in (
                            'knockout', 'league', 'group_stage',
                            'group_knockout', 'double_elimination')),
  cricket_format        text check (cricket_format in ('t10', 't20', 'odi')),
  overs                 integer check (overs between 1 and 50),
  match_minutes         integer check (match_minutes between 5 and 180),
  min_age               integer check (min_age between 3 and 80),
  max_age               integer check (max_age between 3 and 80),
  rules                 text not null default '' check (char_length(rules) <= 1000),
  entry_mode            text not null check (entry_mode in ('captain_only', 'full_squad')),
  min_players           integer not null check (min_players between 1 and 30),
  max_players           integer not null check (max_players between 1 and 30),
  entry_fee             integer not null default 0 check (entry_fee between 0 and 10000000),
  champion_prize        integer check (champion_prize between 0 and 10000000),
  runner_up_prize       integer check (runner_up_prize between 0 and 10000000),
  third_prize           integer check (third_prize between 0 and 10000000),
  awards                text[] not null default '{}',
  prize_note            text not null default '' check (char_length(prize_note) <= 200),
  division              text check (division in (
                          'dhaka', 'chattogram', 'rajshahi', 'khulna',
                          'barishal', 'sylhet', 'rangpur', 'mymensingh')),
  district_code         text,
  area                  jsonb,
  ground                jsonb,
  organizer_name        text not null default '' check (char_length(organizer_name) <= 60),
  organization_name     text not null default '' check (char_length(organization_name) <= 80),
  contact_phone         text not null check (contact_phone ~ '^\+8801[3-9][0-9]{8}$'),
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  check (end_date >= start_date),
  check (max_players >= min_players),
  check (min_age is null or max_age is null or min_age <= max_age)
);

create index if not exists tournaments_organizer_idx on public.tournaments (organizer_id);
create index if not exists tournaments_status_idx on public.tournaments (status);

-- ---- Row Level Security ---------------------------------------------
-- Nobody can read or write a row unless a policy below allows it.
alter table public.tournaments enable row level security;

-- Anyone (even without signing in) can read a tournament once it is published. This is
-- what the public link shows.
drop policy if exists "tournaments: read published" on public.tournaments;
create policy "tournaments: read published"
  on public.tournaments for select
  to anon, authenticated
  using (status in (
    'published', 'registration_open', 'registration_closed', 'ongoing', 'completed'));

-- The organizer can always read their own, including drafts.
drop policy if exists "tournaments: read own" on public.tournaments;
create policy "tournaments: read own"
  on public.tournaments for select
  to authenticated
  using (organizer_id = auth.uid());

-- A person can create a tournament only as themselves, only as a draft or waiting for
-- review (never already published), and not while suspended.
drop policy if exists "tournaments: create own" on public.tournaments;
create policy "tournaments: create own"
  on public.tournaments for insert
  to authenticated
  with check (
    organizer_id = auth.uid()
    and status in ('draft', 'pending_approval')
    and not exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.is_suspended
    )
  );

-- The organizer can change their tournament only while it is a draft or waiting for
-- review, and can not publish it. Publishing is done by an admin (Step 1.14).
drop policy if exists "tournaments: update own before publishing" on public.tournaments;
create policy "tournaments: update own before publishing"
  on public.tournaments for update
  to authenticated
  using (organizer_id = auth.uid() and status in ('draft', 'pending_approval'))
  with check (organizer_id = auth.uid() and status in ('draft', 'pending_approval'));

-- ---- Keep updated_at right ------------------------------------------
create or replace function public.touch_tournament()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists tournaments_touch on public.tournaments;
create trigger tournaments_touch
  before update on public.tournaments
  for each row execute function public.touch_tournament();
