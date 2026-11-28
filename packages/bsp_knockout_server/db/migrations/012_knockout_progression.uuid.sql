-- Step 1.12: Knockout auto-advance. PostgreSQL. Additive only: reuses tournaments / matches / teams from Steps 1.3-1.9.
-- Needs Step 1.7 registrations in tournament_teams(tournament_id, team_id, seed) for byes (or pass registrationsSql to createPgRepo).
-- UUID variant of 012_knockout_progression.sql: use this file when your tables use UUID ids (set ID_SQL_TYPE=uuid for the server).
BEGIN;

ALTER TABLE tournaments
  ADD COLUMN IF NOT EXISTS champion_team_id   UUID REFERENCES teams(id) ON DELETE RESTRICT,
  ADD COLUMN IF NOT EXISTS current_round      SMALLINT,
  ADD COLUMN IF NOT EXISTS progression_status TEXT NOT NULL DEFAULT 'not_started';
ALTER TABLE tournaments
  ADD CONSTRAINT ck_tournaments_progression_status CHECK (progression_status IN ('not_started','in_progress','completed'));

ALTER TABLE matches
  ADD COLUMN IF NOT EXISTS round_type                   TEXT,
  ADD COLUMN IF NOT EXISTS round_number                 SMALLINT,
  ADD COLUMN IF NOT EXISTS bracket_position             SMALLINT,
  ADD COLUMN IF NOT EXISTS next_match_id                UUID REFERENCES matches(id) ON DELETE RESTRICT,
  ADD COLUMN IF NOT EXISTS next_match_slot              CHAR(1),
  ADD COLUMN IF NOT EXISTS winner_team_id               UUID REFERENCES teams(id) ON DELETE RESTRICT,
  ADD COLUMN IF NOT EXISTS result_confirmation_status   TEXT NOT NULL DEFAULT 'none',
  ADD COLUMN IF NOT EXISTS winner_confirmed_at          TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS result_version               INTEGER NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS advanced_team_id             UUID REFERENCES teams(id) ON DELETE RESTRICT,
  ADD COLUMN IF NOT EXISTS loser_next_match_id          UUID REFERENCES matches(id) ON DELETE RESTRICT,
  ADD COLUMN IF NOT EXISTS loser_next_match_slot        CHAR(1),
  ADD COLUMN IF NOT EXISTS loser_advanced_team_id       UUID REFERENCES teams(id) ON DELETE RESTRICT,
  ADD COLUMN IF NOT EXISTS is_bye                       BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS decided_by                   TEXT;

ALTER TABLE matches
  ADD CONSTRAINT ck_matches_round_type CHECK (round_type IS NULL OR round_type IN ('ROUND_OF_32','ROUND_OF_16','QUARTER_FINAL','SEMI_FINAL','FINAL','THIRD_PLACE')),
  ADD CONSTRAINT ck_matches_next_slot CHECK (next_match_slot IS NULL OR next_match_slot IN ('A','B')),
  ADD CONSTRAINT ck_matches_next_pair CHECK ((next_match_id IS NULL) = (next_match_slot IS NULL)),
  ADD CONSTRAINT ck_matches_not_self_next CHECK (next_match_id IS NULL OR next_match_id <> id),
  ADD CONSTRAINT ck_matches_result_status CHECK (result_confirmation_status IN ('none','pending','confirmed','disputed')),
  ADD CONSTRAINT ck_matches_distinct_teams CHECK (team_a_id IS NULL OR team_b_id IS NULL OR team_a_id <> team_b_id),
  ADD CONSTRAINT ck_matches_loser_slot CHECK (loser_next_match_slot IS NULL OR loser_next_match_slot IN ('A','B')),
  ADD CONSTRAINT ck_matches_loser_pair CHECK ((loser_next_match_id IS NULL) = (loser_next_match_slot IS NULL)),
  ADD CONSTRAINT ck_matches_bye_one_team CHECK (NOT is_bye OR (team_a_id IS NOT NULL AND team_b_id IS NULL));

-- Two feeder matches can never claim the same slot; a position exists once per round; exactly one Final per tournament.
CREATE UNIQUE INDEX IF NOT EXISTS uq_matches_next_slot     ON matches (next_match_id, next_match_slot) WHERE next_match_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_matches_bracket_pos   ON matches (tournament_id, round_number, bracket_position) WHERE round_number IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_matches_one_final     ON matches (tournament_id) WHERE round_type = 'FINAL';
CREATE UNIQUE INDEX IF NOT EXISTS uq_matches_loser_slot    ON matches (loser_next_match_id, loser_next_match_slot) WHERE loser_next_match_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS uq_matches_one_third     ON matches (tournament_id) WHERE round_type = 'THIRD_PLACE';
CREATE INDEX        IF NOT EXISTS ix_matches_t_round       ON matches (tournament_id, round_number, bracket_position);

-- Append-only progression history (also the duplicate-event guard).
CREATE TABLE IF NOT EXISTS knockout_progression_log (
  id              BIGSERIAL PRIMARY KEY,
  tournament_id   UUID  NOT NULL REFERENCES tournaments(id) ON DELETE RESTRICT,
  match_id        UUID  NOT NULL REFERENCES matches(id)     ON DELETE RESTRICT,
  result_version  INTEGER NOT NULL,
  action          TEXT    NOT NULL CHECK (action IN ('ADVANCED','CORRECTED','RETRACTED','CHAMPION_DECLARED','CHAMPION_CHANGED','CHAMPION_REVOKED','RESULT_RESET')),
  from_team_id    UUID REFERENCES teams(id),
  to_team_id      UUID REFERENCES teams(id),
  target_match_id UUID REFERENCES matches(id),
  target_slot     CHAR(1) CHECK (target_slot IN ('A','B')),
  loser_team_id   UUID REFERENCES teams(id),
  loser_target_match_id UUID REFERENCES matches(id),
  actor_id        UUID,
  details         JSONB,  -- archived result when an organizer-authorised reset clears a match
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT uq_progression_log_event UNIQUE (match_id, result_version, action)
);
CREATE INDEX IF NOT EXISTS ix_progression_log_t ON knockout_progression_log (tournament_id, created_at);

-- Inconsistencies found when a correction touches a bracket whose later matches already started.
CREATE TABLE IF NOT EXISTS knockout_conflicts (
  id               BIGSERIAL PRIMARY KEY,
  tournament_id    UUID  NOT NULL REFERENCES tournaments(id) ON DELETE RESTRICT,
  source_match_id  UUID  NOT NULL REFERENCES matches(id)     ON DELETE RESTRICT,
  result_version   INTEGER NOT NULL DEFAULT 0,
  previous_team_id UUID REFERENCES teams(id),
  expected_team_id UUID REFERENCES teams(id),
  affected         JSONB   NOT NULL,
  reason           TEXT    NOT NULL,
  status           TEXT    NOT NULL DEFAULT 'open' CHECK (status IN ('open','resolved')),
  resolution       TEXT,   -- auto | retry | reset_downstream
  resolved_by      UUID,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  resolved_at      TIMESTAMPTZ
);
CREATE UNIQUE INDEX IF NOT EXISTS uq_knockout_conflicts_open ON knockout_conflicts (source_match_id) WHERE status = 'open';
CREATE INDEX IF NOT EXISTS ix_knockout_conflicts_t ON knockout_conflicts (tournament_id, status);

COMMIT;
