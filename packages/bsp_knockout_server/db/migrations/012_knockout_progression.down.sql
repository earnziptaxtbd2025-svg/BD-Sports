-- Rollback for Step 1.12 (destroys progression history and conflicts; champion/bracket columns are removed).
BEGIN;
DROP TABLE IF EXISTS knockout_conflicts;
DROP TABLE IF EXISTS knockout_progression_log;
DROP INDEX IF EXISTS uq_matches_next_slot, uq_matches_bracket_pos, uq_matches_one_final, uq_matches_loser_slot, uq_matches_one_third, ix_matches_t_round;
ALTER TABLE matches
  DROP CONSTRAINT IF EXISTS ck_matches_round_type, DROP CONSTRAINT IF EXISTS ck_matches_next_slot, DROP CONSTRAINT IF EXISTS ck_matches_next_pair,
  DROP CONSTRAINT IF EXISTS ck_matches_not_self_next, DROP CONSTRAINT IF EXISTS ck_matches_result_status, DROP CONSTRAINT IF EXISTS ck_matches_distinct_teams,
  DROP CONSTRAINT IF EXISTS ck_matches_loser_slot, DROP CONSTRAINT IF EXISTS ck_matches_loser_pair, DROP CONSTRAINT IF EXISTS ck_matches_bye_one_team;
ALTER TABLE matches
  DROP COLUMN IF EXISTS is_bye, DROP COLUMN IF EXISTS loser_advanced_team_id, DROP COLUMN IF EXISTS loser_next_match_slot, DROP COLUMN IF EXISTS loser_next_match_id,
  DROP COLUMN IF EXISTS advanced_team_id, DROP COLUMN IF EXISTS next_match_slot, DROP COLUMN IF EXISTS next_match_id,
  DROP COLUMN IF EXISTS bracket_position, DROP COLUMN IF EXISTS round_number, DROP COLUMN IF EXISTS round_type;
-- winner_team_id, result_confirmation_status, winner_confirmed_at, result_version, decided_by are left in place (Match Management may use them).
ALTER TABLE tournaments DROP CONSTRAINT IF EXISTS ck_tournaments_progression_status;
ALTER TABLE tournaments DROP COLUMN IF EXISTS progression_status, DROP COLUMN IF EXISTS current_round, DROP COLUMN IF EXISTS champion_team_id;
COMMIT;
