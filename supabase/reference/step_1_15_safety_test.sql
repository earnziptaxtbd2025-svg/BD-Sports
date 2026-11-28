-- Run in a SCRATCH database after the migration. Uses real rows, rolls back at the end.
-- Usage: psql "$DB_URL" -f step_1_15_safety_test.sql   (any RAISE EXCEPTION = a failed test)
begin;
do $$
declare u_admin uuid := gen_random_uuid(); u_a uuid := gen_random_uuid(); u_b uuid := gen_random_uuid(); u_org uuid := gen_random_uuid();
        t_done uuid := gen_random_uuid(); t_live uuid := gen_random_uuid(); rep jsonb; rv jsonb; ok boolean; v int;
begin
  insert into auth.users(id) values (u_admin),(u_a),(u_b),(u_org);
  insert into public.profiles(id, role, full_name) values (u_admin,'admin','Admin'),(u_a,'user','A'),(u_b,'user','B'),(u_org,'organizer','Org');
  insert into public.tournaments(id, name, status, organizer_id) values (t_done,'Done Cup','completed',u_org),(t_live,'Live Cup','ongoing',u_org);

  -- as user A
  perform set_config('request.jwt.claim.sub', u_a::text, true);
  rep := public.submit_report('tournament', t_live, 'fake_tournament', 'এটি একটি ভুয়া টুর্নামেন্ট বলে মনে হচ্ছে, প্রমাণ আছে।', 'k1');
  assert rep->>'status' = 'pending', 'report must start pending';
  assert (public.submit_report('tournament', t_live, 'fake_tournament', 'এটি একটি ভুয়া টুর্নামেন্ট বলে মনে হচ্ছে, প্রমাণ আছে।', 'k1')->>'id') = rep->>'id', 'idempotent retry returns same report';
  begin perform public.submit_report('tournament', t_live, 'fake_tournament', 'আবার একই রিপোর্ট দেওয়া হচ্ছে, কিন্তু ভিন্ন কী।', 'k2'); raise exception 'duplicate not blocked';
  exception when others then assert sqlerrm like '%SAFETY_DUPLICATE_REPORT%', 'duplicate must be blocked'; end;
  begin perform public.submit_report('user', u_a, 'spam', 'নিজেকে রিপোর্ট করার চেষ্টা করছি এখানে।'); raise exception 'self report allowed';
  exception when others then assert sqlerrm like '%SAFETY_SELF_REPORT%', 'self report blocked'; end;
  begin perform public.submit_report('tournament', t_live, 'nope', 'ভুল ক্যাটাগরি দিয়ে চেষ্টা করছি আমি।'); raise exception 'bad category allowed';
  exception when others then assert sqlerrm like '%SAFETY_INVALID_CATEGORY%', 'invalid category blocked'; end;
  begin perform public.admin_list_reports(); raise exception 'non-admin listed reports';
  exception when others then assert sqlerrm like '%SAFETY_FORBIDDEN%', 'non-admin forbidden'; end;

  -- reviews: not completed -> blocked; completed -> ok; 0 and 6 rejected; duplicate blocked; XSS stripped
  begin perform public.submit_review(t_live, 5, 't', 'ভালো টুর্নামেন্ট ছিল, সব ঠিক ছিল।'); raise exception 'review on live tournament';
  exception when others then assert sqlerrm like '%SAFETY_NOT_COMPLETED%'; end;
  foreach v in array array[0, 6] loop
    begin perform public.submit_review(t_done, v, 't', 'ভালো টুর্নামেন্ট ছিল, সব ঠিক ছিল।'); raise exception 'bad rating accepted';
    exception when others then assert sqlerrm like '%SAFETY_INVALID_RATING%', 'rating '||v||' must be rejected'; end;
  end loop;
  rv := public.submit_review(t_done, 4, '<b>Nice</b>', 'ভালো টুর্নামেন্ট ছিল <script>alert(1)</script> সব ঠিক ছিল।');
  assert (select title from public.tournament_reviews where id = (rv->>'id')::uuid) = 'Nice', 'html stripped from title';
  assert (select review_text from public.tournament_reviews where id = (rv->>'id')::uuid) not like '%<script>%', 'script stripped';
  begin perform public.submit_review(t_done, 5, null, 'দ্বিতীয় রিভিউ দেওয়ার চেষ্টা করছি আমি এখন।'); raise exception 'dup review';
  exception when others then assert sqlerrm like '%SAFETY_DUPLICATE_REVIEW%'; end;

  -- user B: cannot edit/delete A's review (IDOR), organizer cannot review
  perform set_config('request.jwt.claim.sub', u_b::text, true);
  begin perform public.update_review((rv->>'id')::uuid, 1, null, 'অন্যের রিভিউ বদলানোর চেষ্টা করছি আমি।'); raise exception 'idor edit';
  exception when others then assert sqlerrm like '%SAFETY_REVIEW_NOT_FOUND%', 'IDOR edit blocked'; end;
  begin perform public.delete_review((rv->>'id')::uuid); raise exception 'idor delete';
  exception when others then assert sqlerrm like '%SAFETY_REVIEW_NOT_FOUND%', 'IDOR delete blocked'; end;
  perform public.submit_review(t_done, 2, null, 'আমার মতে গড়পড়তা মানের ছিল এই আয়োজন।');
  perform set_config('request.jwt.claim.sub', u_org::text, true);
  begin perform public.submit_review(t_done, 5, null, 'আয়োজক নিজের টুর্নামেন্টে রিভিউ দিচ্ছেন।'); raise exception 'organizer reviewed';
  exception when others then assert sqlerrm like '%SAFETY_ORGANIZER_CANNOT_REVIEW%'; end;

  -- rating summary: (4 + 2)/2 = 3.0
  assert (public.rating_summary(t_done)->>'average')::numeric = 3.0 and (public.rating_summary(t_done)->>'total')::int = 2, 'average correct';

  -- admin: workflow + hidden review leaves public list & summary
  perform set_config('request.jwt.claim.sub', u_admin::text, true);
  v := 1;
  begin perform public.admin_set_report_status((rep->>'id')::uuid, 'approved', 'কারণ লিখলাম ঠিকঠাক', 1); raise exception 'skipped under_review';
  exception when others then assert sqlerrm like '%SAFETY_INVALID_TRANSITION%', 'pending->approved blocked'; end;
  perform public.admin_set_report_status((rep->>'id')::uuid, 'under_review', null, 1);
  begin perform public.admin_set_report_status((rep->>'id')::uuid, 'approved', 'কারণ লিখলাম ঠিকঠাক', 1); raise exception 'stale version';
  exception when others then assert sqlerrm like '%SAFETY_CONCURRENT_MODIFICATION%', 'stale version blocked'; end;
  perform public.admin_set_report_status((rep->>'id')::uuid, 'approved', 'যাচাই করে সত্য পাওয়া গেছে', 2);
  perform public.admin_set_report_status((rep->>'id')::uuid, 'resolved', 'আয়োজককে সতর্ক করা হয়েছে', 3);
  begin perform public.admin_set_report_status((rep->>'id')::uuid, 'rejected', 'চূড়ান্ত রিপোর্ট বদলানো যাবে না', 4); raise exception 'final changed';
  exception when others then assert sqlerrm like '%SAFETY_REPORT_FINAL%'; end;
  assert exists(select 1 from public.safety_admin_actions where report_id = (rep->>'id')::uuid and action = 'report_approved'), 'decision history saved';
  assert not exists(select 1 from public.profiles where id = u_org and coalesce(to_jsonb(profiles)->>'is_blocked','false') = 'true'), 'approve never auto-blocks';

  begin perform public.admin_hide_review((rv->>'id')::uuid, 'other', 'short'); raise exception 'hide without reason';
  exception when others then assert sqlerrm like '%SAFETY_REASON_REQUIRED%'; end;
  perform public.admin_hide_review((rv->>'id')::uuid, 'spam', 'এটি স্প্যাম বিজ্ঞাপন, অভিজ্ঞতা নয়');
  assert (public.rating_summary(t_done)->>'total')::int = 1, 'hidden review excluded from summary';
  assert (public.list_reviews(t_done)->>'total')::int = 1, 'hidden review excluded from public list';
  perform public.admin_restore_review((rv->>'id')::uuid);
  assert (public.rating_summary(t_done)->>'total')::int = 2, 'restore brings it back';
  raise notice 'STEP 1.15 SQL TESTS PASSED';
end $$;
rollback;
