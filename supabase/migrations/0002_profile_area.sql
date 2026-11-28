-- =====================================================================
-- Step 1.2: where a person lives.
-- division and district are exact (chosen from lists). The rest is typed by the
-- person: for a village (upazila, union, village) or for a city or town (city, thana,
-- ward, area, road, house). Run after 0001_profiles.sql. Safe to run again.
-- =====================================================================

alter table public.profiles add column if not exists district_code text;
alter table public.profiles add column if not exists area_kind     text;
alter table public.profiles add column if not exists upazila       text;
alter table public.profiles add column if not exists union_name    text;
alter table public.profiles add column if not exists village       text;
alter table public.profiles add column if not exists city          text;
alter table public.profiles add column if not exists thana         text;
alter table public.profiles add column if not exists ward          text;
alter table public.profiles add column if not exists area_name     text;
alter table public.profiles add column if not exists road          text;
alter table public.profiles add column if not exists house         text;
alter table public.profiles add column if not exists details       text;

-- Keep the values small and the kind known.
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'profiles_area_checks') then
    alter table public.profiles add constraint profiles_area_checks check (
      (area_kind is null or area_kind in ('village', 'city'))
      and char_length(coalesce(district_code, '')) <= 40
      and char_length(coalesce(upazila, '')) <= 60
      and char_length(coalesce(union_name, '')) <= 60
      and char_length(coalesce(village, '')) <= 80
      and char_length(coalesce(city, '')) <= 80
      and char_length(coalesce(thana, '')) <= 60
      and char_length(coalesce(ward, '')) <= 20
      and char_length(coalesce(area_name, '')) <= 80
      and char_length(coalesce(road, '')) <= 60
      and char_length(coalesce(house, '')) <= 30
      and char_length(coalesce(details, '')) <= 120
    );
  end if;
end
$$;

-- For "people and tournaments in my district" searches later.
create index if not exists profiles_district_idx on public.profiles (district_code);
