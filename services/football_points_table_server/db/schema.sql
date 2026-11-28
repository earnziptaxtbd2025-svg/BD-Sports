-- Bangladesh Sports Platform — Step 1.10 schema
-- Part A: minimal supporting tables (only because no existing project was provided).
--         If integrating into an existing project, SKIP Part A and map the repository
--         queries in src/repository.js to the existing tables instead.
-- Part B: the Step 1.10 tables (tournament_standings, standings_snapshots) + invalidation triggers.

-- ---------------------------------------------------------------- Part A
CREATE TABLE IF NOT EXISTS users (
  id          INTEGER PRIMARY KEY,
  name        TEXT NOT NULL CHECK (length(trim(name)) > 0),
  role        TEXT NOT NULL CHECK (role IN ('admin', 'organizer', 'user')),
  token_hash  TEXT UNIQUE            -- sha256 of the API token; the raw token is never stored
);

CREATE TABLE IF NOT EXISTS tournaments (
  id            INTEGER PRIMARY KEY,
  name          TEXT NOT NULL CHECK (length(trim(name)) > 0),
  sport         TEXT NOT NULL DEFAULT 'football' CHECK (length(sport) > 0),
  format        TEXT NOT NULL CHECK (format IN ('league', 'group', 'group_knockout')),
  status        TEXT NOT NULL DEFAULT 'upcoming'
                CHECK (status IN ('upcoming', 'ongoing', 'completed', 'cancelled')),
  logo_url      TEXT,
  banner_url    TEXT,
  organizer_id  INTEGER REFERENCES users(id)
);

CREATE TABLE IF NOT EXISTS tournament_groups (
  id             INTEGER PRIMARY KEY,
  tournament_id  INTEGER NOT NULL REFERENCES tournaments(id) ON DELETE CASCADE,
  name           TEXT NOT NULL CHECK (length(trim(name)) > 0),
  UNIQUE (tournament_id, name),
  UNIQUE (id, tournament_id)          -- lets other tables prove a group belongs to a tournament
);

CREATE TABLE IF NOT EXISTS teams (
  id        INTEGER PRIMARY KEY,
  name      TEXT NOT NULL CHECK (length(trim(name)) > 0),
  logo_url  TEXT
);

CREATE TABLE IF NOT EXISTS tournament_teams (
  tournament_id  INTEGER NOT NULL REFERENCES tournaments(id) ON DELETE CASCADE,
  team_id        INTEGER NOT NULL REFERENCES teams(id),
  group_id       INTEGER,
  status         TEXT NOT NULL DEFAULT 'pending'
                 CHECK (status IN ('pending', 'approved', 'rejected', 'withdrawn')),
  PRIMARY KEY (tournament_id, team_id),
  FOREIGN KEY (group_id, tournament_id) REFERENCES tournament_groups(id, tournament_id)
);

CREATE TABLE IF NOT EXISTS matches (
  id             INTEGER PRIMARY KEY,
  tournament_id  INTEGER NOT NULL REFERENCES tournaments(id) ON DELETE CASCADE,
  group_id       INTEGER,
  sport          TEXT NOT NULL DEFAULT 'football',
  home_team_id   INTEGER NOT NULL,
  away_team_id   INTEGER NOT NULL,
  status         TEXT NOT NULL DEFAULT 'scheduled'
                 CHECK (status IN ('scheduled', 'in_progress', 'completed', 'postponed', 'cancelled')),
  scheduled_at   TEXT,
  CHECK (home_team_id <> away_team_id),
  FOREIGN KEY (group_id, tournament_id)        REFERENCES tournament_groups(id, tournament_id),
  FOREIGN KEY (tournament_id, home_team_id)    REFERENCES tournament_teams(tournament_id, team_id),
  FOREIGN KEY (tournament_id, away_team_id)    REFERENCES tournament_teams(tournament_id, team_id)
);
CREATE INDEX IF NOT EXISTS idx_matches_tournament ON matches (tournament_id, status);

CREATE TABLE IF NOT EXISTS match_results (
  match_id    INTEGER PRIMARY KEY REFERENCES matches(id) ON DELETE CASCADE,
  home_goals  INTEGER NOT NULL CHECK (home_goals BETWEEN 0 AND 99),
  away_goals  INTEGER NOT NULL CHECK (away_goals BETWEEN 0 AND 99),
  is_final    INTEGER NOT NULL DEFAULT 1 CHECK (is_final IN (0, 1)),
  recorded_by INTEGER REFERENCES users(id),
  updated_at  TEXT NOT NULL
);

-- ---------------------------------------------------------------- Part B
-- Persisted standings. Always rewritten wholesale from source-of-truth results (never incremented),
-- which is what makes edits, reverts and repeated processing idempotent.
CREATE TABLE IF NOT EXISTS tournament_standings (
  id                INTEGER PRIMARY KEY,
  tournament_id     INTEGER NOT NULL REFERENCES tournaments(id) ON DELETE CASCADE,
  group_id          INTEGER,
  team_id           INTEGER NOT NULL,
  position          INTEGER NOT NULL CHECK (position >= 1),
  is_tied           INTEGER NOT NULL DEFAULT 0 CHECK (is_tied IN (0, 1)),
  matches_played    INTEGER NOT NULL CHECK (matches_played >= 0),
  wins              INTEGER NOT NULL CHECK (wins >= 0),
  draws             INTEGER NOT NULL CHECK (draws >= 0),
  losses            INTEGER NOT NULL CHECK (losses >= 0),
  points            INTEGER NOT NULL CHECK (points >= 0),
  goals_for         INTEGER NOT NULL CHECK (goals_for >= 0),
  goals_against     INTEGER NOT NULL CHECK (goals_against >= 0),
  goal_difference   INTEGER NOT NULL,
  win_percentage    REAL    NOT NULL CHECK (win_percentage BETWEEN 0 AND 100),
  updated_at        TEXT    NOT NULL,
  -- Database-level consistency guards: a row that violates football arithmetic cannot be stored.
  CHECK (matches_played = wins + draws + losses),
  CHECK (points = wins * 3 + draws),
  CHECK (goal_difference = goals_for - goals_against),
  FOREIGN KEY (group_id, tournament_id) REFERENCES tournament_groups(id, tournament_id) ON DELETE CASCADE,
  FOREIGN KEY (tournament_id, team_id)  REFERENCES tournament_teams(tournament_id, team_id) ON DELETE CASCADE
);
-- NULL group_id (league) must still be unique per team, so index on COALESCE.
CREATE UNIQUE INDEX IF NOT EXISTS ux_standings_tournament_group_team
  ON tournament_standings (tournament_id, COALESCE(group_id, 0), team_id);
CREATE INDEX IF NOT EXISTS idx_standings_rank
  ON tournament_standings (tournament_id, group_id, position);

-- One row per tournament whose standings are known to be current.
-- Triggers below delete it whenever any input changes, forcing a trusted recalculation.
CREATE TABLE IF NOT EXISTS standings_snapshots (
  tournament_id    INTEGER PRIMARY KEY REFERENCES tournaments(id) ON DELETE CASCADE,
  computed_at      TEXT NOT NULL,
  engine_version   INTEGER NOT NULL,
  counted_matches  INTEGER NOT NULL CHECK (counted_matches >= 0)
);

-- Invalidation triggers: protect consistency no matter which module writes the inputs.
CREATE TRIGGER IF NOT EXISTS trg_snap_tt_ins AFTER INSERT ON tournament_teams BEGIN
  DELETE FROM standings_snapshots WHERE tournament_id = NEW.tournament_id;
END;
CREATE TRIGGER IF NOT EXISTS trg_snap_tt_upd AFTER UPDATE ON tournament_teams BEGIN
  DELETE FROM standings_snapshots WHERE tournament_id IN (OLD.tournament_id, NEW.tournament_id);
END;
CREATE TRIGGER IF NOT EXISTS trg_snap_tt_del AFTER DELETE ON tournament_teams BEGIN
  DELETE FROM standings_snapshots WHERE tournament_id = OLD.tournament_id;
END;

CREATE TRIGGER IF NOT EXISTS trg_snap_m_ins AFTER INSERT ON matches BEGIN
  DELETE FROM standings_snapshots WHERE tournament_id = NEW.tournament_id;
END;
CREATE TRIGGER IF NOT EXISTS trg_snap_m_upd AFTER UPDATE ON matches BEGIN
  DELETE FROM standings_snapshots WHERE tournament_id IN (OLD.tournament_id, NEW.tournament_id);
END;
CREATE TRIGGER IF NOT EXISTS trg_snap_m_del AFTER DELETE ON matches BEGIN
  DELETE FROM standings_snapshots WHERE tournament_id = OLD.tournament_id;
END;

CREATE TRIGGER IF NOT EXISTS trg_snap_r_ins AFTER INSERT ON match_results BEGIN
  DELETE FROM standings_snapshots
   WHERE tournament_id = (SELECT tournament_id FROM matches WHERE id = NEW.match_id);
END;
CREATE TRIGGER IF NOT EXISTS trg_snap_r_upd AFTER UPDATE ON match_results BEGIN
  DELETE FROM standings_snapshots
   WHERE tournament_id = (SELECT tournament_id FROM matches WHERE id = NEW.match_id);
END;
CREATE TRIGGER IF NOT EXISTS trg_snap_r_del AFTER DELETE ON match_results BEGIN
  DELETE FROM standings_snapshots
   WHERE tournament_id = (SELECT tournament_id FROM matches WHERE id = OLD.match_id);
END;

CREATE TRIGGER IF NOT EXISTS trg_snap_g_ins AFTER INSERT ON tournament_groups BEGIN
  DELETE FROM standings_snapshots WHERE tournament_id = NEW.tournament_id;
END;
CREATE TRIGGER IF NOT EXISTS trg_snap_g_upd AFTER UPDATE ON tournament_groups BEGIN
  DELETE FROM standings_snapshots WHERE tournament_id = NEW.tournament_id;
END;
CREATE TRIGGER IF NOT EXISTS trg_snap_g_del AFTER DELETE ON tournament_groups BEGIN
  DELETE FROM standings_snapshots WHERE tournament_id = OLD.tournament_id;
END;

CREATE TRIGGER IF NOT EXISTS trg_snap_t_upd AFTER UPDATE OF format, sport ON tournaments BEGIN
  DELETE FROM standings_snapshots WHERE tournament_id = NEW.id;
END;
CREATE TRIGGER IF NOT EXISTS trg_snap_teamname_upd AFTER UPDATE OF name, logo_url ON teams BEGIN
  DELETE FROM standings_snapshots
   WHERE tournament_id IN (SELECT tournament_id FROM tournament_teams WHERE team_id = NEW.id);
END;
