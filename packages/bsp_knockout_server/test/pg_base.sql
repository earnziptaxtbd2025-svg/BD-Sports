-- Minimal stand-ins for Steps 1.3/1.7/1.9 tables, used ONLY by the PostgreSQL integration test (runs inside schema kb_test).
CREATE TABLE teams (id BIGSERIAL PRIMARY KEY, name TEXT NOT NULL, logo_url TEXT);
CREATE TABLE tournaments (id BIGSERIAL PRIMARY KEY, name TEXT NOT NULL, logo_url TEXT, status TEXT NOT NULL DEFAULT 'ongoing',
  tournament_type TEXT NOT NULL DEFAULT 'knockout', organizer_id BIGINT NOT NULL);
CREATE TABLE tournament_officials (tournament_id BIGINT REFERENCES tournaments(id), user_id BIGINT, PRIMARY KEY (tournament_id, user_id));
CREATE TABLE matches (id BIGSERIAL PRIMARY KEY, tournament_id BIGINT NOT NULL REFERENCES tournaments(id), match_number INT,
  team_a_id BIGINT REFERENCES teams(id), team_b_id BIGINT REFERENCES teams(id), status TEXT NOT NULL DEFAULT 'upcoming',
  score_a INT, score_b INT, scheduled_at TIMESTAMPTZ, venue TEXT);
CREATE TABLE tournament_teams (tournament_id BIGINT REFERENCES tournaments(id), team_id BIGINT REFERENCES teams(id), seed INT, PRIMARY KEY (tournament_id, team_id));
