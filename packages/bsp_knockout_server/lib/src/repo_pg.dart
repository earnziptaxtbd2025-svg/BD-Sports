import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:bsp_knockout_core/bsp_knockout_core.dart';
import 'package:postgres/postgres.dart';

import 'events.dart';
import 'models.dart';
import 'repository.dart';

/// SQL type of the id columns (`tournaments.id`, `matches.id`, `teams.id`, user ids).
enum PgIdType { bigint, uuid }

/// Parsed `DATABASE_URL` (`postgres://user:pass@host:5432/db?sslmode=require`).
class PgConnectionConfig {
  const PgConnectionConfig(this.endpoint, this.sslMode);

  final Endpoint endpoint;
  final SslMode sslMode;

  factory PgConnectionConfig.fromUrl(String url) {
    final uri = Uri.parse(url);
    final host = uri.host;
    final isLocal = host == 'localhost' || host == '127.0.0.1' || host == '::1';
    final ssl = switch (uri.queryParameters['sslmode']) {
      'disable' => SslMode.disable,
      'verify-full' => SslMode.verifyFull,
      'require' => SslMode.require,
      _ => isLocal ? SslMode.disable : SslMode.require,
    };
    final info = uri.userInfo;
    final colon = info.indexOf(':');
    final user = info.isEmpty ? null : Uri.decodeComponent(colon < 0 ? info : info.substring(0, colon));
    final pass = colon < 0 ? null : Uri.decodeComponent(info.substring(colon + 1));
    final db = uri.path.length > 1 ? uri.path.substring(1) : 'postgres';
    return PgConnectionConfig(
      Endpoint(host: host, port: uri.hasPort ? uri.port : 5432, database: db, username: user, password: pass),
      ssl,
    );
  }
}

/// Handle returned by [PgKnockoutRepo.startListening].
class PgListener {
  PgListener._(this._stop);

  final Future<void> Function() _stop;

  Future<void> stop() => _stop();
}

// Column lists use ::text for ids/char columns so the Dart side never depends on driver-specific decoding.
// ORDER BY clauses below qualify the table name (matches.id) because bare `id` would sort by the text alias.
const String _matchSelect = '''
SELECT id::text AS id, tournament_id::text AS tournament_id, match_number, team_a_id::text AS team_a_id, team_b_id::text AS team_b_id,
  status, score_a, score_b, decided_by, scheduled_at, venue, round_type, round_number, bracket_position,
  next_match_id::text AS next_match_id, next_match_slot::text AS next_match_slot,
  loser_next_match_id::text AS loser_next_match_id, loser_next_match_slot::text AS loser_next_match_slot,
  winner_team_id::text AS winner_team_id, result_confirmation_status, winner_confirmed_at, result_version,
  advanced_team_id::text AS advanced_team_id, loser_advanced_team_id::text AS loser_advanced_team_id, is_bye
  FROM matches''';

const String _tournamentSelect = '''
SELECT t.id::text AS id, t.name, t.logo_url, t.status, t.tournament_type, t.organizer_id::text AS organizer_id,
  t.champion_team_id::text AS champion_team_id, t.current_round, t.progression_status,
  (SELECT string_agg(o.user_id::text, ',') FROM tournament_officials o WHERE o.tournament_id = t.id) AS official_ids
  FROM tournaments t''';

/// Step 1.7 registrations, in seed order. Pass `registrationsSql` if your table differs
/// (it must take the tournament id as \$1 and return a `team_id` column).
const String defaultRegistrationsSql = r'SELECT team_id::text AS team_id FROM tournament_teams WHERE tournament_id = $1 ORDER BY seed NULLS LAST, team_id';

const Set<String> _retryable = {'40P01', '40001'}; // deadlock_detected, serialization_failure
final RegExp _uuidRe = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');

String? _s(Object? v) => v?.toString();
int? _i(Object? v) => v == null ? null : (v is int ? v : int.tryParse(v.toString()));
DateTime? _dt(Object? v) => v is DateTime ? v.toUtc() : null;
Object? _json(Object? v) => v is String ? jsonDecode(v) : v;

MatchRow _matchOf(Map<String, dynamic> r) => MatchRow(
      id: _s(r['id'])!,
      tournamentId: _s(r['tournament_id'])!,
      matchNumber: _i(r['match_number']),
      teamAId: _s(r['team_a_id']),
      teamBId: _s(r['team_b_id']),
      status: (r['status'] ?? MatchStatus.upcoming).toString(),
      scoreA: _i(r['score_a']),
      scoreB: _i(r['score_b']),
      decidedBy: _s(r['decided_by']),
      scheduledAt: _dt(r['scheduled_at']),
      venue: _s(r['venue']),
      roundType: _s(r['round_type']),
      roundNumber: _i(r['round_number']),
      bracketPosition: _i(r['bracket_position']),
      nextMatchId: _s(r['next_match_id']),
      nextMatchSlot: _s(r['next_match_slot']),
      loserNextMatchId: _s(r['loser_next_match_id']),
      loserNextMatchSlot: _s(r['loser_next_match_slot']),
      winnerTeamId: _s(r['winner_team_id']),
      resultStatus: (r['result_confirmation_status'] ?? ResultStatus.none).toString(),
      winnerConfirmedAt: _dt(r['winner_confirmed_at']),
      resultVersion: _i(r['result_version']) ?? 0,
      advancedTeamId: _s(r['advanced_team_id']),
      loserAdvancedTeamId: _s(r['loser_advanced_team_id']),
      isBye: r['is_bye'] == true,
    );

TournamentRow _tournamentOf(Map<String, dynamic> r) {
  final officials = _s(r['official_ids']);
  return TournamentRow(
    id: _s(r['id'])!,
    name: (r['name'] ?? '').toString(),
    logoUrl: _s(r['logo_url']),
    status: (r['status'] ?? 'ongoing').toString(),
    tournamentType: (r['tournament_type'] ?? knockoutType).toString(),
    organizerId: _s(r['organizer_id']),
    officialIds: officials == null || officials.isEmpty ? <String>[] : officials.split(','),
    championTeamId: _s(r['champion_team_id']),
    currentRound: _i(r['current_round']),
    progressionStatus: (r['progression_status'] ?? ProgressionStatus.notStarted).toString(),
  );
}

Map<String, TeamRef> _teamsOf(List<Map<String, dynamic>> rows) => {
      for (final x in rows) _s(x['id'])!: TeamRef(id: _s(x['id'])!, name: (x['name'] ?? '').toString(), logoUrl: _s(x['logo_url'])),
    };

/// PostgreSQL repository (package:postgres v3). Row locks (`SELECT ... FOR UPDATE`) provide the concurrency
/// control; `pg_notify()` inside the transaction delivers live-update signals only after COMMIT (and across
/// server instances). Column names are mapped in the SQL above - adapt them here if your Step 1.3/1.7/1.8/1.9
/// tables differ.
class PgKnockoutRepo implements KnockoutRepository {
  PgKnockoutRepo(this.pool, {required this.endpoint, this.listenSettings, String? registrationsSql, this.idType = PgIdType.bigint})
      : registrationsSql = registrationsSql ?? defaultRegistrationsSql;

  /// Opens a pool from a `DATABASE_URL`.
  factory PgKnockoutRepo.connect(String databaseUrl, {int maxConnections = 10, String? registrationsSql, PgIdType idType = PgIdType.bigint}) {
    final cfg = PgConnectionConfig.fromUrl(databaseUrl);
    final pool = Pool<void>.withEndpoints([cfg.endpoint], settings: PoolSettings(maxConnectionCount: maxConnections, sslMode: cfg.sslMode));
    return PgKnockoutRepo(pool, endpoint: cfg.endpoint, listenSettings: ConnectionSettings(sslMode: cfg.sslMode), registrationsSql: registrationsSql, idType: idType);
  }

  final Pool<void> pool;
  final Endpoint endpoint;
  final ConnectionSettings? listenSettings;
  final String registrationsSql;
  final PgIdType idType;

  @override
  final KnockoutBus bus = KnockoutBus();

  /// Converts a domain id (String) to the value bound to a SQL parameter.
  Object bindId(String id) {
    if (idType == PgIdType.bigint) return int.tryParse(id) ?? -1;
    return _uuidRe.hasMatch(id) ? id : '00000000-0000-0000-0000-000000000000';
  }

  Object? bindIdOrNull(String? id) => id == null ? null : bindId(id);

  /// Join an existing transaction (e.g. Match Management's). Lock the tournament row first.
  KnockoutTx txFromSession(Session session) => _PgTx(session, this);

  @override
  Future<T> withTransaction<T>(Future<T> Function(KnockoutTx tx) fn) async {
    for (var attempt = 1;; attempt++) {
      try {
        return await pool.runTx<T>((session) => fn(_PgTx(session, this)));
      } on ServerException catch (e) {
        if (_retryable.contains(e.code) && attempt < 3) continue; // safe: the whole transaction was rolled back
        rethrow;
      }
    }
  }

  Future<T> _readSnapshot<T>(Future<T> Function(Session s) fn) {
    return pool.runTx<T>((session) async {
      await session.execute('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY');
      return fn(session);
    });
  }

  /// Subscribe this server instance to change notifications from every instance.
  PgListener startListening() {
    var stopped = false;
    Connection? conn;
    StreamSubscription<String>? sub;
    Timer? timer;
    var attempt = 0;
    late Future<void> Function() connect; // assigned below; retry() and connect() call each other

    void retry() {
      if (stopped) return;
      final delayMs = math.min(30000, 1000 * (1 << attempt));
      attempt = math.min(attempt + 1, 10);
      timer = Timer(Duration(milliseconds: delayMs), () => unawaited(connect()));
    }

    Future<void> drop() async {
      final c = conn;
      conn = null;
      await sub?.cancel();
      sub = null;
      if (c != null) {
        try {
          await c.close();
        } catch (_) {
          // already closed
        }
        retry();
      }
    }

    connect = () async {
      if (stopped) return;
      try {
        final c = await Connection.open(endpoint, settings: listenSettings);
        if (stopped) {
          await c.close();
          return;
        }
        conn = c;
        sub = c.channels[changeChannel].listen((payload) {
          if (payload.isNotEmpty) bus.publish(payload);
        });
        attempt = 0;
        unawaited(c.closed.then((_) {
          if (identical(conn, c)) unawaited(drop());
        }));
      } catch (_) {
        retry();
      }
    };
    unawaited(connect());

    return PgListener._(() async {
      stopped = true;
      timer?.cancel();
      await sub?.cancel();
      final c = conn;
      conn = null;
      if (c != null) {
        try {
          await c.close();
        } catch (_) {
          // ignore
        }
      }
    });
  }

  @override
  Future<TournamentRow?> readTournament(String id) async {
    final res = await pool.execute('$_tournamentSelect WHERE t.id = \$1', parameters: [bindId(id)]);
    return res.isEmpty ? null : _tournamentOf(res.first.toColumnMap());
  }

  @override
  Future<BracketRaw?> readBracket(String id) {
    return _readSnapshot<BracketRaw?>((s) async {
      final tr = await s.execute('$_tournamentSelect WHERE t.id = \$1', parameters: [bindId(id)]);
      if (tr.isEmpty) return null;
      final matches = await s.execute('$_matchSelect WHERE tournament_id = \$1', parameters: [bindId(id)]);
      final teamRows = await s.execute(
        r'''SELECT id::text AS id, name, logo_url FROM teams WHERE id IN (
             SELECT team_a_id FROM matches WHERE tournament_id = $1 UNION SELECT team_b_id FROM matches WHERE tournament_id = $1
             UNION SELECT champion_team_id FROM tournaments WHERE id = $1)''',
        parameters: [bindId(id)],
      );
      return BracketRaw(
        tournament: _tournamentOf(tr.first.toColumnMap()),
        teams: _teamsOf(teamRows.map((r) => r.toColumnMap()).toList()),
        matches: matches.map((r) => _matchOf(r.toColumnMap())).toList(),
      );
    });
  }

  @override
  Future<List<ConflictDto>> listConflicts(String tournamentId) async {
    final res = await pool.execute(
      r'''SELECT id::text AS id, source_match_id::text AS source_match_id, result_version, previous_team_id::text AS previous_team_id,
          expected_team_id::text AS expected_team_id, affected, reason, status, resolution, created_at, resolved_at
          FROM knockout_conflicts WHERE tournament_id = $1 ORDER BY knockout_conflicts.id DESC''',
      parameters: [bindId(tournamentId)],
    );
    return res.map((row) {
      final r = row.toColumnMap();
      return ConflictDto(
        id: _s(r['id'])!,
        sourceMatchId: _s(r['source_match_id'])!,
        resultVersion: _i(r['result_version']) ?? 0,
        previousTeamId: _s(r['previous_team_id']),
        expectedTeamId: _s(r['expected_team_id']),
        affected: _affectedOf(r['affected']),
        reason: (r['reason'] ?? '').toString(),
        status: (r['status'] ?? 'open').toString(),
        resolution: _s(r['resolution']),
        createdAt: _dt(r['created_at'])?.toIso8601String(),
        resolvedAt: _dt(r['resolved_at'])?.toIso8601String(),
      );
    }).toList();
  }

  @override
  Future<HistoryPageRaw> listProgressionLog(String tournamentId, {int limit = 100, int? before}) async {
    final res = await pool.execute(
      r'''SELECT l.id, l.action, l.created_at, l.result_version, l.match_id::text AS match_id,
          m.match_number AS match_number, m.round_type AS round_type, l.from_team_id::text AS from_team_id, l.to_team_id::text AS to_team_id,
          tm.match_number AS target_match_number, l.target_slot::text AS target_slot, l.loser_team_id::text AS loser_team_id,
          lm.match_number AS loser_target_match_number
        FROM knockout_progression_log l JOIN matches m ON m.id = l.match_id
        LEFT JOIN matches tm ON tm.id = l.target_match_id LEFT JOIN matches lm ON lm.id = l.loser_target_match_id
        WHERE l.tournament_id = $1 AND ($2::bigint IS NULL OR l.id < $2::bigint) ORDER BY l.id DESC LIMIT $3''',
      parameters: [bindId(tournamentId), before, limit],
    );
    final rows = res.map((row) {
      final r = row.toColumnMap();
      return ProgressionLogRow(
        id: _i(r['id'])!,
        action: r['action'].toString(),
        createdAt: _dt(r['created_at']),
        resultVersion: _i(r['result_version']) ?? 0,
        matchId: _s(r['match_id'])!,
        matchNumber: _i(r['match_number']),
        roundType: _s(r['round_type']),
        fromTeamId: _s(r['from_team_id']),
        toTeamId: _s(r['to_team_id']),
        targetMatchNumber: _i(r['target_match_number']),
        targetSlot: _s(r['target_slot']),
        loserTeamId: _s(r['loser_team_id']),
        loserTargetMatchNumber: _i(r['loser_target_match_number']),
      );
    }).toList();
    final teamRows = await pool.execute(
      r'''SELECT id::text AS id, name, logo_url FROM teams WHERE id IN (
          SELECT from_team_id FROM knockout_progression_log WHERE tournament_id = $1 UNION SELECT to_team_id FROM knockout_progression_log WHERE tournament_id = $1
          UNION SELECT loser_team_id FROM knockout_progression_log WHERE tournament_id = $1)''',
      parameters: [bindId(tournamentId)],
    );
    return HistoryPageRaw(rows: rows, teams: _teamsOf(teamRows.map((r) => r.toColumnMap()).toList()));
  }
}

List<AffectedMatch> _affectedOf(Object? raw) {
  final decoded = _json(raw);
  if (decoded is! List) return <AffectedMatch>[];
  return decoded.map((e) => AffectedMatch.fromJson(Map<String, dynamic>.from(e as Map))).toList();
}

class _PgTx implements KnockoutTx {
  _PgTx(this.s, this.repo);

  final Session s;
  final PgKnockoutRepo repo;

  Future<List<Map<String, dynamic>>> _rows(String sql, [List<Object?>? params]) async {
    final res = await s.execute(sql, parameters: params);
    return res.map((r) => r.toColumnMap()).toList();
  }

  Future<void> _exec(String sql, List<Object?> params) async {
    await s.execute(sql, parameters: params);
  }

  Object _id(String id) => repo.bindId(id);
  Object? _idN(String? id) => repo.bindIdOrNull(id);

  @override
  Future<TournamentRow?> lockTournament(String id) async {
    final rows = await _rows('$_tournamentSelect WHERE t.id = \$1 FOR UPDATE OF t', [_id(id)]);
    return rows.isEmpty ? null : _tournamentOf(rows.first);
  }

  @override
  Future<MatchRow?> lockMatch(String id) async {
    final rows = await _rows('$_matchSelect WHERE id = \$1 FOR UPDATE', [_id(id)]);
    return rows.isEmpty ? null : _matchOf(rows.first);
  }

  @override
  Future<MatchRow?> getMatch(String id) async {
    final rows = await _rows('$_matchSelect WHERE id = \$1', [_id(id)]);
    return rows.isEmpty ? null : _matchOf(rows.first);
  }

  @override
  Future<ConflictRow?> lockConflict(String id) async {
    final rows = await _rows(
      r'''SELECT id::text AS id, tournament_id::text AS tournament_id, source_match_id::text AS source_match_id, affected, status
          FROM knockout_conflicts WHERE id = $1 FOR UPDATE''',
      [_id(id)],
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    return ConflictRow(
      id: _s(r['id'])!,
      tournamentId: _s(r['tournament_id'])!,
      sourceMatchId: _s(r['source_match_id'])!,
      affected: _affectedOf(r['affected']),
      status: (r['status'] ?? 'open').toString(),
    );
  }

  @override
  Future<List<MatchRow>> listMatches(String tournamentId) async {
    final rows = await _rows('$_matchSelect WHERE tournament_id = \$1 ORDER BY round_number NULLS FIRST, bracket_position, match_number, matches.id', [_id(tournamentId)]);
    return rows.map(_matchOf).toList();
  }

  @override
  Future<List<String>> listRegisteredTeams(String tournamentId) async {
    final rows = await _rows(repo.registrationsSql, [_id(tournamentId)]);
    return rows.map((r) => _s(r['team_id'])!).toList();
  }

  @override
  Future<void> setSlot(String matchId, String slot, String? teamId) {
    final col = slot == 'A' ? 'team_a_id' : 'team_b_id'; // whitelisted, never user input
    return _exec('UPDATE matches SET $col = \$2 WHERE id = \$1', [_id(matchId), _idN(teamId)]);
  }

  @override
  Future<void> setMatchAdvanced(String matchId, String? winnerId, String? loserId) =>
      _exec('UPDATE matches SET advanced_team_id = \$2, loser_advanced_team_id = \$3 WHERE id = \$1', [_id(matchId), _idN(winnerId), _idN(loserId)]);

  @override
  Future<void> setChampion(String tournamentId, String? teamId) =>
      _exec('UPDATE tournaments SET champion_team_id = \$2 WHERE id = \$1', [_id(tournamentId), _idN(teamId)]);

  @override
  Future<void> setTournamentProgress(String tournamentId, {required int currentRound, required String progressionStatus}) =>
      _exec('UPDATE tournaments SET current_round = \$2, progression_status = \$3 WHERE id = \$1', [_id(tournamentId), currentRound, progressionStatus]);

  @override
  Future<void> setBracketMeta(String id, BracketMeta m) => _exec(
        r'''UPDATE matches SET round_number = $2, round_type = $3, bracket_position = $4, next_match_id = $5, next_match_slot = $6,
          loser_next_match_id = $7, loser_next_match_slot = $8 WHERE id = $1''',
        [_id(id), m.roundNumber, m.roundType, m.bracketPosition, _idN(m.nextMatchId), m.nextMatchSlot, _idN(m.loserNextMatchId), m.loserNextMatchSlot],
      );

  @override
  Future<void> markBye(String id, String teamId) => _exec(
        r'''UPDATE matches SET is_bye = TRUE, team_a_id = $2, team_b_id = NULL, status = $3, winner_team_id = $2, score_a = NULL, score_b = NULL,
          result_confirmation_status = $4, winner_confirmed_at = now(), result_version = GREATEST(result_version, 1) WHERE id = $1''',
        [_id(id), _id(teamId), MatchStatus.completed, ResultStatus.confirmed],
      );

  @override
  Future<void> resetMatch(String id) => _exec(
        r'''UPDATE matches SET status = $2, score_a = NULL, score_b = NULL, decided_by = NULL, winner_team_id = NULL,
          result_confirmation_status = $3, winner_confirmed_at = NULL, advanced_team_id = NULL, loser_advanced_team_id = NULL,
          result_version = result_version + 1 WHERE id = $1''',
        [_id(id), MatchStatus.upcoming, ResultStatus.none],
      );

  @override
  Future<MatchRow> insertPlaceholderMatch(PlaceholderMatch p) async {
    final rows = await _rows(
      r'''INSERT INTO matches (tournament_id, match_number, status, round_type, round_number, bracket_position, team_a_id)
        VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING id::text AS id''',
      [_id(p.tournamentId), p.matchNumber, MatchStatus.upcoming, p.roundType, p.roundNumber, p.bracketPosition, _idN(p.teamAId)],
    );
    final created = await getMatch(_s(rows.first['id'])!);
    return created!;
  }

  @override
  Future<bool> insertLog(LogInput e) async {
    final res = await s.execute(
      r'''INSERT INTO knockout_progression_log
        (tournament_id, match_id, result_version, action, from_team_id, to_team_id, target_match_id, target_slot, loser_team_id, loser_target_match_id, actor_id, details)
        VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12) ON CONFLICT ON CONSTRAINT uq_progression_log_event DO NOTHING RETURNING id''',
      parameters: [
        _id(e.tournamentId),
        _id(e.matchId),
        e.resultVersion,
        e.action,
        _idN(e.fromTeamId),
        _idN(e.toTeamId),
        _idN(e.targetMatchId),
        e.targetSlot,
        _idN(e.loserTeamId),
        _idN(e.loserTargetMatchId),
        _idN(e.actorId),
        e.details == null ? null : TypedValue(Type.jsonb, e.details),
      ],
    );
    return res.isNotEmpty;
  }

  @override
  Future<String> recordConflict(ConflictInput c) async {
    final rows = await _rows(
      r'''INSERT INTO knockout_conflicts (tournament_id, source_match_id, result_version, previous_team_id, expected_team_id, affected, reason)
        VALUES ($1,$2,$3,$4,$5,$6,$7)
        ON CONFLICT (source_match_id) WHERE status = 'open' DO UPDATE SET result_version = EXCLUDED.result_version,
          previous_team_id = EXCLUDED.previous_team_id, expected_team_id = EXCLUDED.expected_team_id,
          affected = EXCLUDED.affected, reason = EXCLUDED.reason RETURNING id::text AS id''',
      [
        _id(c.tournamentId),
        _id(c.sourceMatchId),
        c.resultVersion,
        _idN(c.previousTeamId),
        _idN(c.expectedTeamId),
        TypedValue(Type.jsonb, c.affected.map((a) => a.toJson()).toList()),
        c.reason,
      ],
    );
    return _s(rows.first['id'])!;
  }

  @override
  Future<void> resolveConflicts(String matchId, {String resolution = 'auto', String? actorId}) => _exec(
        r'''UPDATE knockout_conflicts SET status = 'resolved', resolved_at = now(), resolution = $2, resolved_by = $3
          WHERE source_match_id = $1 AND status = 'open' ''',
        [_id(matchId), resolution, _idN(actorId)],
      );

  @override
  Future<void> notifyChanged(String tournamentId) => _exec(r'SELECT pg_notify($1, $2)', [changeChannel, tournamentId]); // delivered on COMMIT only
}
