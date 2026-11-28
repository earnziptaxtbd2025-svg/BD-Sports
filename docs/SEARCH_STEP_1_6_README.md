# BD Sports - Step 1.6 Search & Filter

Copy `lib/`, `supabase/` and `test/` into the project root, then apply the
files in `patches/` by hand.

## NOT verified
This was written without access to your project and without a Flutter SDK.
`flutter analyze`, `flutter test` and a build were NOT run. Import paths of
existing files (palette, AppStrings, GlassCard, NeonButton, AppBadge,
EmptyStateCard, AppTheme, backendConfiguredProvider, TournamentStatusBadge)
and the column names below are assumptions. Fix by editing imports/names.

## Assumed backend (document of missing dependencies)
- tournaments: id, name, sport ('football'/'cricket'), status (Step 1.4 codes),
  format (knockout, league, group_stage, group_knockout, double_elimination,
  other), entry_fee, prize_total, prize_info, start_date, end_date, poster_url,
  village_name, ground_name, area_name, division_id..village_id (uuid).
- teams (Step 1.7, not built yet): id, name, sport, logo_url, village_name,
  area_name, location ids. search_teams is created only if the table exists.
- locations(id, parent_id, level, name_bn, name_en), level = division |
  district | upazila | union | village.
- Team ground search is NOT implemented: no team-ground relation is known.
- Detail routes: passed in as callbacks; not invented.
- Offline cache: `LocalSearchSource` must be provided by the project.

## Status mapping (Step 1.4 -> filter)
Upcoming = published, registration_open, registration_closed.
Ongoing = ongoing. Completed = completed. Draft, pending approval and
cancelled are never searchable.

## Known limitations
- Free = entry_fee 0; paid = entry_fee > 0; null fee is in neither.
- Tournaments without dates are excluded when a date filter is on.
- Bangla text is matched as typed (no Unicode normalisation, no digit mapping).
- Filters set for tournaments stay stored when viewing Teams but are not used.
