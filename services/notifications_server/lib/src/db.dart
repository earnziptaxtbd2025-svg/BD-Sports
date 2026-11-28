/// SQLite storage layer (schema + connection helpers).
import 'package:sqlite3/sqlite3.dart';

const String schema = r"""
CREATE TABLE IF NOT EXISTS users(
  id INTEGER PRIMARY KEY, name TEXT NOT NULL, area TEXT,
  is_admin INTEGER NOT NULL DEFAULT 0, is_active INTEGER NOT NULL DEFAULT 1,
  token_hash TEXT UNIQUE, created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')));
CREATE INDEX IF NOT EXISTS ix_users_area ON users(area);

CREATE TABLE IF NOT EXISTS tournaments(
  id INTEGER PRIMARY KEY, organizer_id INTEGER NOT NULL REFERENCES users(id),
  name TEXT NOT NULL, sport TEXT NOT NULL, location TEXT, area TEXT,
  status TEXT NOT NULL DEFAULT 'draft' CHECK(status IN
    ('draft','pending_approval','published','registration_open','registration_closed','ongoing','completed')),
  start_date TEXT, registration_deadline TEXT, logo_url TEXT,
  timezone TEXT NOT NULL DEFAULT 'Asia/Dhaka',
  published_at TEXT, reg_open_seq INTEGER NOT NULL DEFAULT 0, reg_close_seq INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')));

CREATE TABLE IF NOT EXISTS teams(
  id INTEGER PRIMARY KEY, name TEXT NOT NULL, captain_id INTEGER REFERENCES users(id) ON DELETE SET NULL);
CREATE TABLE IF NOT EXISTS team_members(
  team_id INTEGER NOT NULL REFERENCES teams(id) ON DELETE CASCADE,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE, PRIMARY KEY(team_id,user_id));
CREATE INDEX IF NOT EXISTS ix_tm_user ON team_members(user_id);
CREATE TABLE IF NOT EXISTS tournament_teams(
  tournament_id INTEGER NOT NULL REFERENCES tournaments(id) ON DELETE CASCADE,
  team_id INTEGER NOT NULL REFERENCES teams(id) ON DELETE CASCADE, PRIMARY KEY(tournament_id,team_id));
CREATE INDEX IF NOT EXISTS ix_tt_team ON tournament_teams(team_id);

CREATE TABLE IF NOT EXISTS matches(
  id INTEGER PRIMARY KEY, tournament_id INTEGER NOT NULL REFERENCES tournaments(id) ON DELETE CASCADE,
  home_team_id INTEGER REFERENCES teams(id), away_team_id INTEGER REFERENCES teams(id),
  match_number INTEGER, scheduled_at TEXT, venue TEXT,
  status TEXT NOT NULL DEFAULT 'scheduled' CHECK(status IN ('scheduled','postponed','cancelled','completed','live')),
  schedule_version INTEGER NOT NULL DEFAULT 0);
CREATE INDEX IF NOT EXISTS ix_matches_sched ON matches(status, scheduled_at);

CREATE TABLE IF NOT EXISTS notification_preferences(
  id INTEGER PRIMARY KEY, user_id INTEGER NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
  new_tournament_enabled INTEGER NOT NULL DEFAULT 1 CHECK(new_tournament_enabled IN (0,1)),
  registration_started_enabled INTEGER NOT NULL DEFAULT 1 CHECK(registration_started_enabled IN (0,1)),
  registration_closed_enabled INTEGER NOT NULL DEFAULT 1 CHECK(registration_closed_enabled IN (0,1)),
  match_schedule_changed_enabled INTEGER NOT NULL DEFAULT 1 CHECK(match_schedule_changed_enabled IN (0,1)),
  tomorrow_match_enabled INTEGER NOT NULL DEFAULT 1 CHECK(tomorrow_match_enabled IN (0,1)),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')), updated_at TEXT NOT NULL);

CREATE TABLE IF NOT EXISTS notification_events(
  id INTEGER PRIMARY KEY,
  event_type TEXT NOT NULL CHECK(event_type IN
    ('new_tournament','registration_started','registration_closed','match_schedule_change','tomorrow_match')),
  source_entity_type TEXT NOT NULL CHECK(source_entity_type IN ('tournament','match')),
  event_reference_id INTEGER NOT NULL, event_version INTEGER NOT NULL,
  idempotency_key TEXT NOT NULL UNIQUE, payload TEXT NOT NULL DEFAULT '{}',
  processing_status TEXT NOT NULL DEFAULT 'pending'
    CHECK(processing_status IN ('pending','processing','done','failed','dead')),
  attempts INTEGER NOT NULL DEFAULT 0, last_error TEXT, claimed_at TEXT,
  created_at TEXT NOT NULL, processed_at TEXT,
  UNIQUE(event_type, event_reference_id, event_version));
CREATE INDEX IF NOT EXISTS ix_events_status ON notification_events(processing_status, id);

CREATE TABLE IF NOT EXISTS user_notifications(
  id INTEGER PRIMARY KEY, user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  event_id INTEGER NOT NULL REFERENCES notification_events(id),
  notification_type TEXT NOT NULL, title TEXT NOT NULL, message TEXT NOT NULL,
  tournament_id INTEGER REFERENCES tournaments(id) ON DELETE SET NULL,
  match_id INTEGER REFERENCES matches(id) ON DELETE SET NULL,
  action_type TEXT NOT NULL, action_target TEXT NOT NULL, image_url TEXT, payload TEXT NOT NULL DEFAULT '{}',
  is_read INTEGER NOT NULL DEFAULT 0 CHECK(is_read IN (0,1)),
  created_at TEXT NOT NULL, read_at TEXT,
  UNIQUE(user_id, event_id));
CREATE INDEX IF NOT EXISTS ix_un_user_id ON user_notifications(user_id, id DESC);
CREATE INDEX IF NOT EXISTS ix_un_user_unread ON user_notifications(user_id, is_read);

CREATE TABLE IF NOT EXISTS device_tokens(
  id INTEGER PRIMARY KEY, user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  device_token TEXT NOT NULL UNIQUE, platform TEXT NOT NULL CHECK(platform IN ('android','ios','web')),
  is_active INTEGER NOT NULL DEFAULT 1, last_used_at TEXT, created_at TEXT NOT NULL);
CREATE INDEX IF NOT EXISTS ix_dt_user ON device_tokens(user_id, is_active);

CREATE TABLE IF NOT EXISTS push_deliveries(
  id INTEGER PRIMARY KEY, notification_id INTEGER NOT NULL REFERENCES user_notifications(id) ON DELETE CASCADE,
  device_token_id INTEGER NOT NULL REFERENCES device_tokens(id) ON DELETE CASCADE,
  status TEXT NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','sent','failed','invalid')),
  attempts INTEGER NOT NULL DEFAULT 0, last_error TEXT, next_attempt_at TEXT NOT NULL, updated_at TEXT NOT NULL,
  UNIQUE(notification_id, device_token_id));
CREATE INDEX IF NOT EXISTS ix_push_due ON push_deliveries(status, next_attempt_at);
""";

/// Opens a connection: busy timeout 30 s, foreign keys ON, WAL for file databases.
Database connect(String path) {
  final conn = sqlite3.open(path);
  conn.execute('PRAGMA busy_timeout=30000');
  conn.execute('PRAGMA foreign_keys=ON');
  if (path != ':memory:') {
    conn.execute('PRAGMA journal_mode=WAL');
  }
  return conn;
}

void initSchema(Database conn) {
  conn.execute(schema);
}

/// Short write transaction (BEGIN IMMEDIATE) - commits, or rolls back and rethrows.
T tx<T>(Database conn, T Function() body) {
  conn.execute('BEGIN IMMEDIATE');
  late T result;
  try {
    result = body();
  } catch (_) {
    try {
      conn.execute('ROLLBACK');
    } catch (_) {
      // transaction already rolled back by SQLite
    }
    rethrow;
  }
  conn.execute('COMMIT');
  return result;
}

/// First row or null.
Row? fetchOne(Database conn, String sql, [List<Object?> params = const []]) {
  final rs = conn.select(sql, params);
  return rs.isEmpty ? null : rs.first;
}

List<Row> fetchAll(Database conn, String sql, [List<Object?> params = const []]) =>
    conn.select(sql, params).toList();

/// First column of the first row as int (for COUNT(*) etc.).
int scalarInt(Database conn, String sql, [List<Object?> params = const []]) {
  final row = fetchOne(conn, sql, params);
  return (row == null ? 0 : row.values.first as int?) ?? 0;
}
