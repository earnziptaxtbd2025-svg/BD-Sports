-- =====================================================================
-- STEP 1.15 — BASIC SAFETY (Reports, Admin Review, Tournament Reviews)
-- PostgreSQL / Supabase. Idempotent where possible. All access goes through
-- SECURITY DEFINER functions; tables are RLS-locked (no direct client access).
-- ASSUMES: public.profiles(id uuid = auth.users.id, role, full_name/name,
--          avatar_url, is_blocked) and public.tournaments(id uuid, name/title,
--          status, organizer_id, location). Missing optional columns are
--          tolerated (read via to_jsonb), but the tables themselves must exist.
-- =====================================================================
create extension if not exists pgcrypto;

-- ---------- settings & categories (configurable) ----------
create table if not exists public.safety_settings (key text primary key, value jsonb not null);
insert into public.safety_settings(key, value) values
 ('report_desc_min','20'),('report_desc_max','1000'),
 ('review_text_min','10'),('review_text_max','1500'),('review_title_max','80'),
 ('report_per_hour','5'),('report_per_day','15'),
 ('review_per_hour','3'),('review_edit_max','10'),
 ('report_cooldown_days','7'),('review_window_days','30'),('review_edit_window_days','14'),
 ('needs_attention_threshold','3'),('needs_attention_days','14')
on conflict (key) do nothing;

create table if not exists public.report_categories (
  target_type text not null check (target_type in ('tournament','user','review')),
  key text not null, label_en text not null, label_bn text not null,
  default_priority text not null default 'medium' check (default_priority in ('low','medium','high','critical')),
  description_required boolean not null default true,
  is_active boolean not null default true, sort_order int not null default 0,
  primary key (target_type, key)
);
insert into public.report_categories(target_type,key,label_en,label_bn,default_priority,description_required,sort_order) values
 ('tournament','fake_tournament','Fake Tournament','ভুয়া টুর্নামেন্ট','high',true,1),
 ('tournament','incorrect_information','Incorrect Information','ভুল তথ্য','medium',true,2),
 ('tournament','fake_organizer','Fake Organizer','ভুয়া আয়োজক','high',true,3),
 ('tournament','misleading_prize','Misleading Prize Information','বিভ্রান্তিকর পুরস্কারের তথ্য','medium',true,4),
 ('tournament','suspicious_fee','Suspicious Registration Fee','সন্দেহজনক রেজিস্ট্রেশন ফি','high',true,5),
 ('tournament','already_cancelled','Tournament Already Cancelled','টুর্নামেন্ট আগেই বাতিল','medium',true,6),
 ('tournament','inappropriate_content','Inappropriate Content','অনুপযুক্ত কন্টেন্ট','medium',true,7),
 ('tournament','duplicate_tournament','Duplicate Tournament','ডুপ্লিকেট টুর্নামেন্ট','low',true,8),
 ('tournament','other','Other','অন্যান্য','low',true,9),
 ('user','fake_profile','Fake Profile','ভুয়া প্রোফাইল','medium',true,1),
 ('user','impersonation','Impersonation','অন্যের পরিচয় ব্যবহার','high',true,2),
 ('user','fraud_scam','Fraud or Scam','প্রতারণা বা স্ক্যাম','critical',true,3),
 ('user','harassment','Harassment','হয়রানি','high',true,4),
 ('user','abusive_behaviour','Abusive Behaviour','আপত্তিকর আচরণ','high',true,5),
 ('user','fake_promotion','Fake Tournament Promotion','ভুয়া টুর্নামেন্ট প্রচার','medium',true,6),
 ('user','misleading_information','Misleading Information','বিভ্রান্তিকর তথ্য','medium',true,7),
 ('user','spam','Spam','স্প্যাম','low',true,8),
 ('user','other','Other','অন্যান্য','low',true,9),
 ('review','spam','Spam','স্প্যাম','low',true,1),
 ('review','abusive_language','Abusive/Offensive Language','অশালীন ভাষা','medium',true,2),
 ('review','personal_information','Personal Information Shared','ব্যক্তিগত তথ্য প্রকাশ','high',true,3),
 ('review','off_topic','Off-topic','প্রাসঙ্গিক নয়','low',true,4),
 ('review','fake_not_participant','Fake / Not a Participant','ভুয়া / অংশগ্রহণকারী নয়','medium',true,5),
 ('review','other','Other','অন্যান্য','low',true,6)
on conflict do nothing;

-- ---------- reports ----------
create sequence if not exists public.report_ref_seq;
create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  reference_id text not null unique,
  reporter_id uuid not null references auth.users(id) on delete cascade,
  target_type text not null check (target_type in ('tournament','user','review')),
  target_id text not null,
  category_key text not null,
  description text not null,
  evidence_reference text,
  target_snapshot jsonb not null default '{}'::jsonb,
  priority text not null default 'medium' check (priority in ('low','medium','high','critical')),
  status text not null default 'pending' check (status in ('pending','under_review','approved','rejected','resolved')),
  assigned_to uuid references auth.users(id),
  reviewed_by uuid references auth.users(id),
  reviewed_at timestamptz,
  decision text check (decision in ('approved','rejected')),
  decision_reason text,
  resolution_note text,
  idempotency_key text,
  version int not null default 1,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  foreign key (target_type, category_key) references public.report_categories(target_type, key)
);
create index if not exists reports_status_idx on public.reports(status, priority, created_at);
create index if not exists reports_target_idx on public.reports(target_type, target_id);
create index if not exists reports_reporter_idx on public.reports(reporter_id, created_at desc);
create index if not exists reports_created_idx on public.reports(created_at desc);
-- one OPEN report per reporter+target+category (duplicate guard, race-safe)
create unique index if not exists reports_open_dup_uq on public.reports(reporter_id, target_type, target_id, category_key)
  where status in ('pending','under_review');
create unique index if not exists reports_idem_uq on public.reports(reporter_id, idempotency_key) where idempotency_key is not null;

create table if not exists public.report_notes (
  id uuid primary key default gen_random_uuid(),
  report_id uuid not null references public.reports(id) on delete cascade,
  admin_id uuid not null references auth.users(id),
  note text not null, created_at timestamptz not null default now()
);
create index if not exists report_notes_report_idx on public.report_notes(report_id, created_at);

-- Single place for admin action history. If your Step 1.14 already has an admin
-- action log table, change ONLY the body of safety_log_admin_action() to write there.
create table if not exists public.safety_admin_actions (
  id uuid primary key default gen_random_uuid(),
  admin_id uuid not null, action text not null, target_type text, target_id text,
  report_id uuid, reason text, meta jsonb default '{}'::jsonb, created_at timestamptz not null default now()
);

-- ---------- tournament reviews ----------
create table if not exists public.tournament_reviews (
  id uuid primary key default gen_random_uuid(),
  tournament_id text not null references public.tournaments(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  rating smallint not null check (rating between 1 and 5),
  title text, review_text text not null,
  status text not null default 'visible' check (status in ('visible','hidden')),
  is_verified_participant boolean not null default false,
  edit_count int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create unique index if not exists reviews_one_active_uq on public.tournament_reviews(tournament_id, user_id) where deleted_at is null;
create index if not exists reviews_list_idx on public.tournament_reviews(tournament_id, status, created_at desc) where deleted_at is null;
create index if not exists reviews_rating_idx on public.tournament_reviews(tournament_id, rating) where deleted_at is null and status='visible';

create table if not exists public.review_moderation_history (
  id uuid primary key default gen_random_uuid(),
  review_id uuid not null references public.tournament_reviews(id) on delete cascade,
  admin_id uuid not null, action text not null check (action in ('hide','restore')),
  reason_category text, reason text, created_at timestamptz not null default now()
);

alter table public.safety_settings enable row level security;
alter table public.report_categories enable row level security;
alter table public.reports enable row level security;
alter table public.report_notes enable row level security;
alter table public.safety_admin_actions enable row level security;
alter table public.tournament_reviews enable row level security;
alter table public.review_moderation_history enable row level security;
revoke all on public.safety_settings, public.report_categories, public.reports, public.report_notes,
  public.safety_admin_actions, public.tournament_reviews, public.review_moderation_history from anon, authenticated;
-- (no RLS policies on purpose: clients can ONLY use the functions below)

-- ---------- helpers ----------
create or replace function public.safety_cfg(k text, d int) returns int language sql stable as
$$ select coalesce((select (value #>> '{}')::int from public.safety_settings where key = k), d) $$;

create or replace function public.safety_is_admin() returns boolean language sql stable security definer set search_path = public as
$$ select exists(select 1 from public.profiles p where p.id = auth.uid() and coalesce(to_jsonb(p)->>'account_role', to_jsonb(p)->>'role', '') in ('admin','super_admin','moderator')) $$;

create or replace function public.safety_is_blocked(uid uuid) returns boolean language sql stable security definer set search_path = public as
$$ select coalesce((select coalesce((to_jsonb(p)->>'is_suspended')::boolean,false) from public.profiles p where p.id = uid), false) $$;

create or replace function public.safety_clean(t text) returns text language sql immutable as
$$ select btrim(regexp_replace(regexp_replace(coalesce(t,''), '<[^>]*>', '', 'g'), '[\x01-\x08\x0B\x0C\x0E-\x1F]', '', 'g')) $$;

create or replace function public.safety_text_ok(t text) returns boolean language sql immutable as
$$ select not (t ~* '(https?://|www\.|\.com\b|\.net\b|\.xyz\b)' or t ~ '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'
               or t ~ '(\+?88)?0?1[3-9][0-9]{8}' or t ~ '(.)\1{7,}') $$;

create or replace function public.safety_log_admin_action(p_action text, p_target_type text, p_target_id text, p_report uuid, p_reason text)
returns void language sql security definer set search_path = public as
$$ insert into public.safety_admin_actions(admin_id, action, target_type, target_id, report_id, reason)
   values (auth.uid(), p_action, p_target_type, p_target_id, p_report, p_reason) $$;

-- Best-effort notification hook (Step 1.13 integration). Inserts into public.notifications(user_id,type,title,message)
-- when that table exists; ANY failure is swallowed so a notification problem can never break a report/review.
-- If your notification table/columns differ, change ONLY the EXECUTE line below.
create or replace function public.safety_notify(p_user uuid, p_type text, p_title text, p_body text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_user is null or to_regclass('public.notifications') is null then return; end if;
  begin
    execute 'insert into public.notifications(user_id, type, title, message) values ($1,$2,$3,$4)' using p_user, p_type, p_title, p_body;
  exception when others then null;
  end;
end $$;

-- Participation cannot be verified without a reliable registration table.
-- ADAPT this function to your Team Registration data; until then it returns false
-- and NO "Verified Participation" badge is ever shown (no fake verification).
create or replace function public.safety_is_verified_participant(p_user uuid, p_tournament text)
returns boolean language sql stable security definer set search_path = public as $$ select false $$;

create or replace function public.safety_err(code text) returns void language plpgsql as
$$ begin raise exception 'SAFETY_%', code using errcode = 'P0001'; end $$;

-- ---------- REPORT SUBMISSION ----------
create or replace function public.submit_report(p_target_type text, p_target_id text, p_category text,
  p_description text, p_idempotency_key text default null, p_new_incident boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_cat record; v_row jsonb; v_snap jsonb; v_desc text; v_id uuid; v_ref text; v_existing public.reports;
begin
  if v_uid is null then perform safety_err('NOT_AUTHENTICATED'); end if;
  if safety_is_blocked(v_uid) then perform safety_err('ACCOUNT_BLOCKED'); end if;
  if p_idempotency_key is not null then
    select * into v_existing from public.reports where reporter_id = v_uid and idempotency_key = p_idempotency_key;
    if found then return jsonb_build_object('id', v_existing.id, 'reference_id', v_existing.reference_id, 'status', v_existing.status); end if;
  end if;
  select * into v_cat from public.report_categories where target_type = p_target_type and key = p_category and is_active;
  if not found then perform safety_err('INVALID_CATEGORY'); end if;

  if p_target_type = 'tournament' then
    select to_jsonb(t) into v_row from public.tournaments t where t.id = p_target_id;
    if v_row is null then perform safety_err('TARGET_NOT_FOUND'); end if;
    if v_row->>'organizer_id' = v_uid::text then perform safety_err('OWN_TARGET'); end if;
    v_snap := jsonb_build_object('name', coalesce(v_row->>'name', v_row->>'title'), 'status', v_row->>'status',
              'organizer_id', v_row->>'organizer_id', 'location', v_row->>'location');
  elsif p_target_type = 'user' then
    if p_target_id = v_uid::text then perform safety_err('SELF_REPORT'); end if;
    select to_jsonb(p) into v_row from public.profiles p where p.id::text = p_target_id;
    if v_row is null then perform safety_err('TARGET_NOT_FOUND'); end if;
    v_snap := jsonb_build_object('name', coalesce(v_row->>'full_name', v_row->>'name'), 'role', v_row->>'role', 'is_blocked', coalesce(v_row->>'is_blocked','false'));
  else
    select to_jsonb(r) into v_row from public.tournament_reviews r where r.id::text = p_target_id and r.deleted_at is null;
    if v_row is null then perform safety_err('TARGET_NOT_FOUND'); end if;
    if v_row->>'user_id' = v_uid::text then perform safety_err('SELF_REPORT'); end if;
    v_snap := jsonb_build_object('rating', v_row->>'rating', 'text', left(v_row->>'review_text', 300), 'status', v_row->>'status', 'tournament_id', v_row->>'tournament_id');
  end if;

  v_desc := safety_clean(p_description);
  if (v_cat.description_required or p_category = 'other' or v_desc <> '')
     and (char_length(v_desc) < safety_cfg('report_desc_min',20) or char_length(v_desc) > safety_cfg('report_desc_max',1000)) then
    perform safety_err('INVALID_DESCRIPTION'); end if;

  if exists(select 1 from public.reports where reporter_id=v_uid and target_type=p_target_type and target_id=p_target_id
            and category_key=p_category and status in ('pending','under_review')) then perform safety_err('DUPLICATE_REPORT'); end if;
  if not coalesce(p_new_incident,false) and exists(select 1 from public.reports where reporter_id=v_uid and target_type=p_target_type
       and target_id=p_target_id and category_key=p_category
       and created_at > now() - make_interval(days => safety_cfg('report_cooldown_days',7))) then perform safety_err('DUPLICATE_REPORT'); end if;

  if (select count(*) from public.reports where reporter_id=v_uid and created_at > now()-interval '1 hour') >= safety_cfg('report_per_hour',5)
  or (select count(*) from public.reports where reporter_id=v_uid and created_at > now()-interval '1 day') >= safety_cfg('report_per_day',15)
  then perform safety_err('RATE_LIMIT'); end if;

  v_ref := 'RPT-' || to_char(now(),'YYYY') || '-' || lpad(nextval('public.report_ref_seq')::text, 6, '0');
  begin
    insert into public.reports(reference_id, reporter_id, target_type, target_id, category_key, description, target_snapshot, priority, idempotency_key)
    values (v_ref, v_uid, p_target_type, p_target_id, p_category, v_desc, v_snap, v_cat.default_priority, p_idempotency_key)
    returning id into v_id;
  exception when unique_violation then perform safety_err('DUPLICATE_REPORT');
  end;
  perform safety_notify(v_uid, 'report_submitted', 'রিপোর্ট জমা হয়েছে', 'আপনার রিপোর্ট ' || v_ref || ' জমা হয়েছে। Admin বিষয়টি পর্যালোচনা করবেন।');
  return jsonb_build_object('id', v_id, 'reference_id', v_ref, 'status', 'pending');
end $$;

create or replace function public.my_reports(p_limit int default 20, p_offset int default 0)
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'total', (select count(*) from public.reports where reporter_id = auth.uid()),
    'items', coalesce((select jsonb_agg(x) from (
      select reference_id, target_type, category_key, created_at,
             case status when 'pending' then 'submitted' when 'under_review' then 'under_review' else 'decision_made' end as status
      from public.reports where reporter_id = auth.uid()
      order by created_at desc, id limit least(greatest(p_limit,1),50) offset greatest(p_offset,0)) x), '[]'::jsonb))
$$;

create or replace function public.list_report_categories(p_target_type text) returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(to_jsonb(c) - 'is_active' order by c.sort_order), '[]'::jsonb)
  from public.report_categories c where c.target_type = p_target_type and c.is_active $$;

-- ---------- ADMIN: reports ----------
create or replace function public.admin_set_report_status(p_report_id uuid, p_new_status text, p_reason text, p_expected_version int)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r public.reports; v_reason text := safety_clean(p_reason);
begin
  if not safety_is_admin() then perform safety_err('FORBIDDEN'); end if;
  select * into r from public.reports where id = p_report_id for update;
  if not found then perform safety_err('REPORT_NOT_FOUND'); end if;
  if r.version <> p_expected_version then perform safety_err('CONCURRENT_MODIFICATION'); end if;
  if r.reporter_id = auth.uid() or (r.target_type='user' and r.target_id = auth.uid()::text) then perform safety_err('CONFLICT_OF_INTEREST'); end if;
  if r.status in ('resolved','rejected') then perform safety_err('REPORT_FINAL'); end if;
  if not ((r.status='pending' and p_new_status='under_review') or (r.status='under_review' and p_new_status in ('approved','rejected'))
       or (r.status='approved' and p_new_status='resolved')) then perform safety_err('INVALID_TRANSITION'); end if;
  if p_new_status in ('approved','rejected','resolved') and char_length(v_reason) < 10 then perform safety_err('REASON_REQUIRED'); end if;
  update public.reports set status = p_new_status, version = version + 1, updated_at = now(),
     assigned_to = coalesce(assigned_to, auth.uid()),
     reviewed_by = case when p_new_status in ('under_review','approved','rejected') then auth.uid() else reviewed_by end,
     reviewed_at = case when p_new_status in ('under_review','approved','rejected') then now() else reviewed_at end,
     decision = case when p_new_status in ('approved','rejected') then p_new_status else decision end,
     decision_reason = case when p_new_status in ('approved','rejected') then v_reason else decision_reason end,
     resolution_note = case when p_new_status = 'resolved' then v_reason else resolution_note end
   where id = p_report_id returning * into r;
  perform safety_log_admin_action('report_' || p_new_status, r.target_type, r.target_id, r.id, v_reason);
  -- neutral wording on purpose: never reveals what action (if any) was taken against the target
  perform safety_notify(r.reporter_id, 'report_update', 'রিপোর্ট আপডেট',
    case p_new_status when 'under_review' then 'আপনার রিপোর্ট ' || r.reference_id || ' পর্যালোচনা শুরু হয়েছে।'
                      else 'আপনার রিপোর্ট ' || r.reference_id || ' পর্যালোচনা করা হয়েছে। সহযোগিতার জন্য ধন্যবাদ।' end);
  return jsonb_build_object('id', r.id, 'status', r.status, 'version', r.version);
end $$;

create or replace function public.admin_claim_report(p_report_id uuid, p_release boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r public.reports;
begin
  if not safety_is_admin() then perform safety_err('FORBIDDEN'); end if;
  select * into r from public.reports where id = p_report_id for update;
  if not found then perform safety_err('REPORT_NOT_FOUND'); end if;
  if r.status in ('resolved','rejected') then perform safety_err('REPORT_FINAL'); end if;
  if p_release then
    if r.assigned_to is not null and r.assigned_to <> auth.uid() then perform safety_err('ALREADY_CLAIMED'); end if;
    update public.reports set assigned_to = null, version = version + 1, updated_at = now() where id = r.id returning * into r;
  else
    if r.assigned_to is not null and r.assigned_to <> auth.uid() then perform safety_err('ALREADY_CLAIMED'); end if;
    update public.reports set assigned_to = auth.uid(), version = version + 1, updated_at = now() where id = r.id returning * into r;
  end if;
  return jsonb_build_object('id', r.id, 'assigned_to', r.assigned_to, 'version', r.version);
end $$;

create or replace function public.admin_add_report_note(p_report_id uuid, p_note text) returns void
language plpgsql security definer set search_path = public as $$
declare n text := safety_clean(p_note);
begin
  if not safety_is_admin() then perform safety_err('FORBIDDEN'); end if;
  if char_length(n) < 2 or char_length(n) > 2000 then perform safety_err('INVALID_DESCRIPTION'); end if;
  if not exists(select 1 from public.reports where id = p_report_id) then perform safety_err('REPORT_NOT_FOUND'); end if;
  insert into public.report_notes(report_id, admin_id, note) values (p_report_id, auth.uid(), n);
end $$;

create or replace function public.admin_list_reports(p_status text default null, p_type text default null, p_category text default null,
  p_priority text default null, p_search text default null, p_from timestamptz default null, p_to timestamptz default null,
  p_assigned text default null, p_limit int default 20, p_offset int default 0)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_total int; v_items jsonb; v_s text := nullif(btrim(coalesce(p_search,'')),'');
begin
  if not safety_is_admin() then perform safety_err('FORBIDDEN'); end if;
  with f as (
    select r.* from public.reports r
    where (p_status is null or r.status = p_status) and (p_type is null or r.target_type = p_type)
      and (p_category is null or r.category_key = p_category) and (p_priority is null or r.priority = p_priority)
      and (p_from is null or r.created_at >= p_from) and (p_to is null or r.created_at <= p_to)
      and (p_assigned is null or (p_assigned = 'me' and r.assigned_to = auth.uid()) or (p_assigned = 'unassigned' and r.assigned_to is null))
      and (v_s is null or r.reference_id ilike '%' || v_s || '%' or r.reporter_id::text = v_s or r.target_id::text = v_s))
  select (select count(*) from f), coalesce(jsonb_agg(x), '[]'::jsonb) into v_total, v_items from (
    select f.id, f.reference_id, f.target_type, f.target_id, f.category_key, f.priority, f.status, f.created_at, f.assigned_to, f.version,
      f.reporter_id, coalesce(to_jsonb(rp)->>'full_name', to_jsonb(rp)->>'name') as reporter_name,
      coalesce(f.target_snapshot->>'name', f.target_snapshot->>'text') as target_label,
      (select count(distinct r2.reporter_id) from public.reports r2 where r2.target_type = f.target_type and r2.target_id = f.target_id
         and r2.created_at > now() - make_interval(days => safety_cfg('needs_attention_days',14))) >= safety_cfg('needs_attention_threshold',3) as needs_attention
    from f left join public.profiles rp on rp.id = f.reporter_id
    order by case f.status when 'pending' then 0 when 'under_review' then 1 else 2 end,
             case f.priority when 'critical' then 0 when 'high' then 1 when 'medium' then 2 else 3 end, f.created_at asc, f.id
    limit least(greatest(p_limit,1),100) offset greatest(p_offset,0)) x;
  return jsonb_build_object('total', v_total, 'items', v_items);
end $$;

create or replace function public.admin_report_summary() returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not safety_is_admin() then perform safety_err('FORBIDDEN'); end if;
  return jsonb_build_object(
    'total', (select count(*) from public.reports),
    'pending', (select count(*) from public.reports where status='pending'),
    'under_review', (select count(*) from public.reports where status='under_review'),
    'approved', (select count(*) from public.reports where status='approved'),
    'rejected', (select count(*) from public.reports where status='rejected'),
    'resolved', (select count(*) from public.reports where status='resolved'),
    'high_priority_open', (select count(*) from public.reports where status in ('pending','under_review') and priority in ('high','critical')),
    'needs_attention_targets', (select count(*) from (select target_type, target_id from public.reports
        where created_at > now() - make_interval(days => safety_cfg('needs_attention_days',14))
        group by 1,2 having count(distinct reporter_id) >= safety_cfg('needs_attention_threshold',3)) q),
    'oldest_pending_at', (select min(created_at) from public.reports where status='pending'),
    'avg_resolution_hours', (select round((avg(extract(epoch from (updated_at - created_at)))/3600)::numeric, 1) from public.reports where status in ('resolved','rejected')),
    'by_category', coalesce((select jsonb_agg(jsonb_build_object('target_type',target_type,'category',category_key,'count',c))
        from (select target_type, category_key, count(*) c from public.reports group by 1,2 order by c desc limit 10) z), '[]'::jsonb));
end $$;

create or replace function public.admin_get_report(p_report_id uuid) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare r public.reports; v_target jsonb; v_reporter jsonb;
begin
  if not safety_is_admin() then perform safety_err('FORBIDDEN'); end if;
  select * into r from public.reports where id = p_report_id;
  if not found then perform safety_err('REPORT_NOT_FOUND'); end if;
  select jsonb_build_object('id', p.id, 'name', coalesce(to_jsonb(p)->>'full_name', to_jsonb(p)->>'name')) into v_reporter from public.profiles p where p.id = r.reporter_id;
  if r.target_type = 'tournament' then
    select jsonb_build_object('id', t.id, 'name', coalesce(to_jsonb(t)->>'name', to_jsonb(t)->>'title'), 'status', to_jsonb(t)->>'status',
      'organizer_id', to_jsonb(t)->>'organizer_id', 'location', to_jsonb(t)->>'location',
      'organizer_name', (select coalesce(to_jsonb(o)->>'full_name', to_jsonb(o)->>'name') from public.profiles o where o.id::text = to_jsonb(t)->>'organizer_id'))
      into v_target from public.tournaments t where t.id = r.target_id;
  elsif r.target_type = 'user' then
    select jsonb_build_object('id', p.id, 'name', coalesce(to_jsonb(p)->>'full_name', to_jsonb(p)->>'name'), 'role', to_jsonb(p)->>'role',
      'is_blocked', coalesce(to_jsonb(p)->>'is_suspended','false')) into v_target from public.profiles p where p.id::text = r.target_id;
  else
    select jsonb_build_object('id', x.id, 'rating', x.rating, 'text', x.review_text, 'status', x.status, 'user_id', x.user_id, 'tournament_id', x.tournament_id)
      into v_target from public.tournament_reviews x where x.id::text = r.target_id;
  end if;
  return jsonb_build_object('report', to_jsonb(r) - 'idempotency_key', 'reporter', v_reporter, 'target_current', v_target,
    'distinct_reporters', (select count(distinct reporter_id) from public.reports where target_type = r.target_type and target_id = r.target_id),
    'history', coalesce((select jsonb_agg(jsonb_build_object('id',h.id,'reference_id',h.reference_id,'status',h.status,'category',h.category_key,'created_at',h.created_at) order by h.created_at desc)
        from public.reports h where h.target_type = r.target_type and h.target_id = r.target_id and h.id <> r.id), '[]'::jsonb),
    'notes', coalesce((select jsonb_agg(jsonb_build_object('id',n.id,'admin_id',n.admin_id,'note',n.note,'created_at',n.created_at) order by n.created_at)
        from public.report_notes n where n.report_id = r.id), '[]'::jsonb));
end $$;

-- ---------- REVIEWS ----------
create or replace function public.safety_review_block_reason(p_uid uuid, p_tid uuid) returns text
language plpgsql stable security definer set search_path = public as $$
declare t jsonb; v_done timestamptz;
begin
  if p_uid is null then return 'NOT_AUTHENTICATED'; end if;
  if safety_is_blocked(p_uid) then return 'ACCOUNT_BLOCKED'; end if;
  select to_jsonb(x) into t from public.tournaments x where x.id = p_tid;
  if t is null then return 'TARGET_NOT_FOUND'; end if;
  if lower(coalesce(t->>'status','')) <> 'completed' then return 'NOT_COMPLETED'; end if;
  if t->>'organizer_id' = p_uid::text then return 'ORGANIZER_CANNOT_REVIEW'; end if;
  v_done := coalesce((t->>'completed_at')::timestamptz, (t->>'end_date')::timestamptz);
  if v_done is not null and safety_cfg('review_window_days',30) > 0
     and now() > v_done + make_interval(days => safety_cfg('review_window_days',30)) then return 'REVIEW_WINDOW_CLOSED'; end if;
  if exists(select 1 from public.tournament_reviews where tournament_id = p_tid and user_id = p_uid and deleted_at is null) then return 'DUPLICATE_REVIEW'; end if;
  return null;
end $$;

create or replace function public.review_eligibility(p_tournament text) returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_reason text := safety_review_block_reason(auth.uid(), p_tournament); v_mine jsonb;
begin
  select jsonb_build_object('id', r.id, 'rating', r.rating, 'title', r.title, 'review_text', r.review_text, 'status', r.status, 'edit_count', r.edit_count)
    into v_mine from public.tournament_reviews r where r.tournament_id = p_tournament and r.user_id = auth.uid() and r.deleted_at is null;
  return jsonb_build_object('eligible', v_reason is null, 'reason', v_reason, 'my_review', v_mine);
end $$;

create or replace function public.safety_validate_review(p_rating int, p_title text, p_text text, out o_title text, out o_text text)
language plpgsql stable as $$
begin
  if p_rating is null or p_rating < 1 or p_rating > 5 then perform safety_err('INVALID_RATING'); end if;
  o_title := safety_clean(p_title); o_text := safety_clean(p_text);
  if char_length(o_text) < safety_cfg('review_text_min',10) or char_length(o_text) > safety_cfg('review_text_max',1500)
     or char_length(o_title) > safety_cfg('review_title_max',80) then perform safety_err('INVALID_REVIEW_TEXT'); end if;
  if not safety_text_ok(o_text) or not safety_text_ok(o_title) then perform safety_err('SPAM_CONTENT'); end if;
end $$;

create or replace function public.submit_review(p_tournament text, p_rating int, p_title text, p_text text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_reason text; v_t text; v_x text; v_id uuid;
begin
  if v_uid is null then perform safety_err('NOT_AUTHENTICATED'); end if;
  select o_title, o_text into v_t, v_x from public.safety_validate_review(p_rating, p_title, p_text);
  if (select count(*) from public.tournament_reviews where user_id = v_uid and created_at > now() - interval '1 hour') >= safety_cfg('review_per_hour',3)
    then perform safety_err('RATE_LIMIT'); end if;
  v_reason := safety_review_block_reason(v_uid, p_tournament);
  if v_reason is not null then perform safety_err(v_reason); end if;
  begin
    insert into public.tournament_reviews(tournament_id, user_id, rating, title, review_text, is_verified_participant)
    values (p_tournament, v_uid, p_rating, nullif(v_t,''), v_x, safety_is_verified_participant(v_uid, p_tournament)) returning id into v_id;
  exception when unique_violation then perform safety_err('DUPLICATE_REVIEW');
  end;
  perform safety_notify(v_uid, 'review_submitted', 'রিভিউ জমা হয়েছে', 'আপনার রিভিউ সফলভাবে জমা হয়েছে। ধন্যবাদ!');
  return jsonb_build_object('id', v_id);
end $$;

create or replace function public.update_review(p_review uuid, p_rating int, p_title text, p_text text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare r public.tournament_reviews; v_t text; v_x text;
begin
  if auth.uid() is null then perform safety_err('NOT_AUTHENTICATED'); end if;
  select * into r from public.tournament_reviews where id = p_review and user_id = auth.uid() and deleted_at is null for update;
  if not found then perform safety_err('REVIEW_NOT_FOUND'); end if;  -- same answer for "not yours": no IDOR leak
  if r.status <> 'visible' then perform safety_err('REVIEW_LOCKED'); end if;
  if now() > r.created_at + make_interval(days => safety_cfg('review_edit_window_days',14)) or r.edit_count >= safety_cfg('review_edit_max',10)
    then perform safety_err('EDIT_WINDOW_CLOSED'); end if;
  select o_title, o_text into v_t, v_x from public.safety_validate_review(p_rating, p_title, p_text);
  update public.tournament_reviews set rating = p_rating, title = nullif(v_t,''), review_text = v_x, edit_count = edit_count + 1, updated_at = now() where id = r.id;
  return jsonb_build_object('id', r.id);
end $$;

create or replace function public.delete_review(p_review uuid) returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then perform safety_err('NOT_AUTHENTICATED'); end if;
  update public.tournament_reviews set deleted_at = now(), updated_at = now() where id = p_review and user_id = auth.uid() and deleted_at is null;
  if not found then perform safety_err('REVIEW_NOT_FOUND'); end if;
end $$;

create or replace function public.rating_summary(p_tournament text) returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('total', count(*), 'average', coalesce(round(avg(rating)::numeric, 1), 0),
    'counts', jsonb_build_object('5', count(*) filter (where rating=5), '4', count(*) filter (where rating=4), '3', count(*) filter (where rating=3),
                                 '2', count(*) filter (where rating=2), '1', count(*) filter (where rating=1)))
  from public.tournament_reviews where tournament_id = p_tournament and status = 'visible' and deleted_at is null $$;

create or replace function public.list_reviews(p_tournament text, p_sort text default 'recent', p_limit int default 10, p_offset int default 0)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_total int; v_items jsonb;
begin
  select count(*) into v_total from public.tournament_reviews where tournament_id = p_tournament and status='visible' and deleted_at is null;
  select coalesce(jsonb_agg(x), '[]'::jsonb) into v_items from (
    select r.id, r.rating, r.title, r.review_text, r.created_at, r.updated_at, (r.edit_count > 0) as edited, r.is_verified_participant,
           (r.user_id = auth.uid()) as is_mine,
           coalesce(to_jsonb(p)->>'full_name', to_jsonb(p)->>'name', 'User') as reviewer_name, to_jsonb(p)->>'avatar_url' as reviewer_avatar
    from public.tournament_reviews r left join public.profiles p on p.id = r.user_id
    where r.tournament_id = p_tournament and r.status = 'visible' and r.deleted_at is null
    order by case when p_sort = 'highest' then r.rating end desc nulls last, case when p_sort = 'lowest' then r.rating end asc nulls last,
             r.created_at desc, r.id
    limit least(greatest(p_limit,1),50) offset greatest(p_offset,0)) x;
  return jsonb_build_object('total', v_total, 'items', v_items);
end $$;

create or replace function public.admin_list_reviews(p_status text default null, p_tournament text default null, p_rating int default null,
  p_reported_only boolean default false, p_limit int default 20, p_offset int default 0)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_total int; v_items jsonb;
begin
  if not safety_is_admin() then perform safety_err('FORBIDDEN'); end if;
  with f as (select r.* from public.tournament_reviews r where r.deleted_at is null and (p_status is null or r.status = p_status)
      and (p_tournament is null or r.tournament_id = p_tournament) and (p_rating is null or r.rating = p_rating)
      and (not coalesce(p_reported_only,false) or exists(select 1 from public.reports rp where rp.target_type='review' and rp.target_id = r.id::text)))
  select (select count(*) from f), coalesce(jsonb_agg(x), '[]'::jsonb) into v_total, v_items from (
    select f.id, f.tournament_id, f.user_id, f.rating, f.title, f.review_text, f.status, f.created_at,
           (select count(*) from public.reports rp where rp.target_type='review' and rp.target_id = f.id::text) as report_count
    from f order by f.created_at desc, f.id limit least(greatest(p_limit,1),100) offset greatest(p_offset,0)) x;
  return jsonb_build_object('total', v_total, 'items', v_items);
end $$;

create or replace function public.admin_hide_review(p_review uuid, p_reason_category text, p_reason text) returns void
language plpgsql security definer set search_path = public as $$
declare v_r text := safety_clean(p_reason);
begin
  if not safety_is_admin() then perform safety_err('FORBIDDEN'); end if;
  if p_reason_category not in ('spam','abusive_language','personal_information','off_topic','fake_not_participant','other') then perform safety_err('REASON_REQUIRED'); end if;
  if char_length(v_r) < 10 then perform safety_err('REASON_REQUIRED'); end if;
  update public.tournament_reviews set status = 'hidden', updated_at = now() where id = p_review and deleted_at is null and status = 'visible';
  if not found then perform safety_err('REVIEW_NOT_FOUND'); end if;
  insert into public.review_moderation_history(review_id, admin_id, action, reason_category, reason) values (p_review, auth.uid(), 'hide', p_reason_category, v_r);
  perform safety_notify((select user_id from public.tournament_reviews where id = p_review), 'review_hidden', 'আপনার রিভিউ লুকানো হয়েছে',
    'কমিউনিটি নিয়ম অনুযায়ী রিভিউটি লুকানো হয়েছে (কারণ: ' || p_reason_category || ')।');
  perform safety_log_admin_action('review_hide', 'review', p_review, null, v_r);
end $$;

create or replace function public.admin_restore_review(p_review uuid, p_reason text default 'Restored by admin') returns void
language plpgsql security definer set search_path = public as $$
declare v_r text := safety_clean(p_reason);
begin
  if not safety_is_admin() then perform safety_err('FORBIDDEN'); end if;
  update public.tournament_reviews set status = 'visible', updated_at = now() where id = p_review and deleted_at is null and status = 'hidden';
  if not found then perform safety_err('REVIEW_NOT_FOUND'); end if;
  insert into public.review_moderation_history(review_id, admin_id, action, reason) values (p_review, auth.uid(), 'restore', v_r);
  perform safety_notify((select user_id from public.tournament_reviews where id = p_review), 'review_restored', 'আপনার রিভিউ আবার দৃশ্যমান',
    'পর্যালোচনার পর আপনার রিভিউটি আবার প্রকাশিত হয়েছে।');
  perform safety_log_admin_action('review_restore', 'review', p_review, null, v_r);
end $$;

-- ---------- grants ----------
-- Only OUR functions are touched (never other modules' functions).
revoke execute on function public.submit_report(text,uuid,text,text,text,boolean), public.my_reports(int,int),
  public.review_eligibility(uuid), public.submit_review(uuid,int,text,text), public.update_review(uuid,int,text,text), public.delete_review(uuid),
  public.admin_set_report_status(uuid,text,text,int), public.admin_claim_report(uuid,boolean), public.admin_add_report_note(uuid,text),
  public.admin_list_reports(text,text,text,text,text,timestamptz,timestamptz,text,int,int), public.admin_report_summary(), public.admin_get_report(uuid),
  public.admin_list_reviews(text,uuid,int,boolean,int,int), public.admin_hide_review(uuid,text,text), public.admin_restore_review(uuid,text),
  public.safety_log_admin_action(text,text,uuid,uuid,text), public.safety_review_block_reason(uuid,uuid), public.safety_is_blocked(uuid),
  public.safety_is_verified_participant(uuid,uuid) from public, anon;
grant execute on function public.rating_summary(uuid), public.list_reviews(uuid,text,int,int), public.list_report_categories(text) to anon, authenticated;
grant execute on function public.submit_report(text,uuid,text,text,text,boolean), public.my_reports(int,int),
  public.review_eligibility(uuid), public.submit_review(uuid,int,text,text), public.update_review(uuid,int,text,text), public.delete_review(uuid),
  public.admin_set_report_status(uuid,text,text,int), public.admin_claim_report(uuid,boolean), public.admin_add_report_note(uuid,text),
  public.admin_list_reports(text,text,text,text,text,timestamptz,timestamptz,text,int,int), public.admin_report_summary(), public.admin_get_report(uuid),
  public.admin_list_reviews(text,uuid,int,boolean,int,int), public.admin_hide_review(uuid,text,text), public.admin_restore_review(uuid,text) to authenticated;

revoke execute on function public.safety_notify(uuid,text,text,text) from public, anon;
