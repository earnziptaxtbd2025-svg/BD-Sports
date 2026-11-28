-- STEP 1.14 backend reference (PostgreSQL / Supabase style). NOT TESTED.
-- Adapt table / column names to your real schema (Krom 3). Reversible: see DOWN at bottom.
-- Security idea: the app NEVER updates status directly; it calls these functions,
-- which re-check admin role, status transition and row lock on the server.

-- A. Admin action log (append-only: no UPDATE/DELETE policy for anyone)
create table if not exists admin_action_logs (
  id uuid primary key default gen_random_uuid(),
  admin_id uuid not null references users(id),
  action_type text not null,
  target_type text not null check (target_type in ('tournament','user','organizer')),
  target_id text not null,
  previous_status text,
  new_status text,
  reason text,
  created_at timestamptz not null default now()
);
create index if not exists idx_aal_created on admin_action_logs (created_at desc);
create index if not exists idx_aal_target on admin_action_logs (target_type, target_id);

-- B. Approval metadata (only if your tournaments table lacks these)
alter table tournaments add column if not exists approved_by uuid references users(id);
alter table tournaments add column if not exists approved_at timestamptz;
alter table tournaments add column if not exists rejection_reason text;
alter table tournaments add column if not exists updated_at timestamptz default now();
alter table tournaments add column if not exists version int not null default 1;

-- Search / filter indexes
create index if not exists idx_tournaments_status_submitted on tournaments (status, created_at);
create index if not exists idx_users_created on users (created_at desc);

create or replace function is_active_admin(uid uuid) returns boolean
language sql stable security definer as $$
  select exists (select 1 from users where id = uid and role = 'admin' and status = 'active');
$$;

create or replace function admin_approve_tournament(p_id uuid, p_expected_version int)
returns tournaments language plpgsql security definer as $$
declare t tournaments;
begin
  if not is_active_admin(auth.uid()) then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into t from tournaments where id = p_id for update;          -- row lock = concurrency safe
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  if t.status = 'published' then raise exception 'already_approved' using errcode = '23505'; end if;
  if t.status <> 'pending_approval' then raise exception 'invalid_transition' using errcode = '23514'; end if;
  if t.version <> p_expected_version then raise exception 'concurrent_action' using errcode = '40001'; end if;
  update tournaments set status='published', approved_by=auth.uid(), approved_at=now(),
         updated_at=now(), version=version+1 where id = p_id returning * into t;
  insert into admin_action_logs(admin_id, action_type, target_type, target_id, previous_status, new_status)
  values (auth.uid(), 'tournamentApproved', 'tournament', p_id::text, 'pending_approval', 'published');
  return t;
end $$;

create or replace function admin_reject_tournament(p_id uuid, p_reason text, p_expected_version int)
returns tournaments language plpgsql security definer as $$
declare t tournaments;
begin
  if not is_active_admin(auth.uid()) then raise exception 'forbidden' using errcode = '42501'; end if;
  if length(trim(coalesce(p_reason,''))) < 5 then raise exception 'reason_required' using errcode = '22023'; end if;
  select * into t from tournaments where id = p_id for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  if t.status <> 'pending_approval' then raise exception 'invalid_transition' using errcode = '23514'; end if;
  if t.version <> p_expected_version then raise exception 'concurrent_action' using errcode = '40001'; end if;
  update tournaments set status='rejected', rejection_reason=trim(p_reason),
         updated_at=now(), version=version+1 where id = p_id returning * into t;
  insert into admin_action_logs(admin_id, action_type, target_type, target_id, previous_status, new_status, reason)
  values (auth.uid(), 'tournamentRejected', 'tournament', p_id::text, 'pending_approval', 'rejected', trim(p_reason));
  return t;
end $$;

create or replace function admin_set_user_blocked(p_id uuid, p_blocked boolean, p_reason text default null)
returns users language plpgsql security definer as $$
declare u users; active_admins int;
begin
  if not is_active_admin(auth.uid()) then raise exception 'forbidden' using errcode = '42501'; end if;
  select * into u from users where id = p_id for update;
  if not found then raise exception 'not_found' using errcode = 'P0002'; end if;
  if p_blocked then
    if u.id = auth.uid() then raise exception 'self_block' using errcode = '22023'; end if;
    if u.status = 'blocked' then raise exception 'already_blocked' using errcode = '23505'; end if;
    select count(*) into active_admins from users where role='admin' and status='active';
    if u.role = 'admin' and active_admins <= 1 then raise exception 'last_admin' using errcode = '22023'; end if;
  elsif u.status = 'active' then raise exception 'already_active' using errcode = '23505';
  end if;
  update users set status = case when p_blocked then 'blocked' else 'active' end where id = p_id returning * into u;
  insert into admin_action_logs(admin_id, action_type, target_type, target_id, previous_status, new_status, reason)
  values (auth.uid(), case when p_blocked then 'userBlocked' else 'userUnblocked' end, 'user', p_id::text,
          case when p_blocked then 'active' else 'blocked' end, u.status, p_reason);
  return u;
end $$;

-- Organizer block/unblock: same pattern on your organizers table (admin_set_organizer_blocked).
-- RLS: enable on admin_action_logs and allow SELECT only where is_active_admin(auth.uid()); no INSERT/UPDATE/DELETE policies.
-- Also enforce "blocked user / blocked organizer cannot act" inside your existing create/join policies.

-- DOWN
-- drop function if exists admin_set_user_blocked(uuid, boolean, text);
-- drop function if exists admin_reject_tournament(uuid, text, int);
-- drop function if exists admin_approve_tournament(uuid, int);
-- drop function if exists is_active_admin(uuid);
-- drop table if exists admin_action_logs;
