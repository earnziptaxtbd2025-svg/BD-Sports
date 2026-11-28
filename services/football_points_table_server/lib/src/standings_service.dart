import 'package:sqlite3/sqlite3.dart';

import 'db.dart';
import 'engine.dart';
import 'errors.dart';
import 'repository.dart' as repo;

const Set<String> _groupedFormats = {'group', 'group_knockout'};

/// ISO-8601 UTC timestamp with millisecond precision (e.g. 2026-01-01T00:00:00.000Z).
String isoMillis(DateTime t) =>
    DateTime.fromMillisecondsSinceEpoch(t.millisecondsSinceEpoch, isUtc: true)
        .toIso8601String();

class TournamentInfo {
  const TournamentInfo({
    required this.id,
    required this.name,
    required this.sport,
    required this.format,
    required this.status,
    this.logoUrl,
    this.bannerUrl,
    required this.usesGroups,
  });

  final int id;
  final String name;
  final String sport;
  final String format;
  final String status;
  final String? logoUrl;
  final String? bannerUrl;
  final bool usesGroups;

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'sport': sport,
        'format': format,
        'status': status,
        'logoUrl': logoUrl,
        'bannerUrl': bannerUrl,
        'usesGroups': usesGroups,
      };
}

class StandingsSummary {
  const StandingsSummary({
    required this.teamCount,
    required this.completedMatches,
    required this.hasTeams,
    required this.hasCompletedMatches,
  });

  final int teamCount;
  final int completedMatches;
  final bool hasTeams;
  final bool hasCompletedMatches;

  Map<String, Object?> toJson() => {
        'teamCount': teamCount,
        'completedMatches': completedMatches,
        'hasTeams': hasTeams,
        'hasCompletedMatches': hasCompletedMatches,
      };
}

/// What the public API returns for a tournament's points table.
class StandingsPayload {
  const StandingsPayload({
    required this.tournament,
    required this.groups,
    required this.tables,
    required this.summary,
    required this.generatedAt,
  });

  final TournamentInfo tournament;
  final List<GroupInfo> groups;
  final List<StandingsTable> tables;
  final StandingsSummary summary;
  final String generatedAt;

  StandingsPayload withTables(List<StandingsTable> tables) => StandingsPayload(
        tournament: tournament,
        groups: groups,
        tables: tables,
        summary: summary,
        generatedAt: generatedAt,
      );

  /// [teamUrl] (when given) adds a `teamUrl` key to every row.
  Map<String, Object?> toJson({String? Function(int teamId)? teamUrl}) => {
        'tournament': tournament.toJson(),
        'groups': [for (final g in groups) g.toJson()],
        'tables': [for (final t in tables) t.toJson(teamUrl: teamUrl)],
        'summary': summary.toJson(),
        'generatedAt': generatedAt,
      };
}

class ComputedTables {
  const ComputedTables({
    required this.tournament,
    required this.groups,
    required this.tables,
    required this.skipped,
    required this.countedMatches,
  });

  final Map<String, Object?> tournament;
  final List<GroupInfo> groups;
  final List<StandingsTable> tables;
  final List<SkippedMatch> skipped;
  final int countedMatches;
}

/// Load inputs from the database and run the pure engine. Writes nothing.
ComputedTables computeTables(Database db, int tournamentId) {
  final tournament = repo.getTournament(db, tournamentId);
  if (tournament == null) throw Errors.tournamentNotFound(tournamentId);
  if (tournament['sport'] != 'football') {
    throw Errors.unsupportedSport(tournament['sport']);
  }

  final groups = repo.getGroups(db, tournamentId);
  final teams = repo.getRegisteredTeams(db, tournamentId);
  final matches = repo.getMatchesWithResults(db, tournamentId);

  final EngineResult result;
  try {
    result = calculateStandings(
      format: tournament['format'] as String,
      groups: groups,
      teams: teams,
      matches: matches,
    );
  } catch (err) {
    throw Errors.calculationFailed(err);
  }
  return ComputedTables(
    tournament: tournament,
    groups: groups,
    tables: result.tables,
    skipped: result.skipped,
    countedMatches: result.countedMatches,
  );
}

/// Trusted full recalculation: recompute from source-of-truth results and replace the stored rows,
/// atomically. Idempotent by construction — running it N times gives the same table as running it once.
StandingsPayload recalculateTournament(Database db, int tournamentId, {DateTime? now}) {
  final at = now ?? DateTime.now();
  return transaction(db, () {
    final computed = computeTables(db, tournamentId);
    repo.replaceStandings(
      db,
      tournamentId,
      computed.tables,
      now: isoMillis(at),
      engineVersion: engineVersion,
      countedMatches: computed.countedMatches,
    );
    return _readPayload(db, tournamentId);
  });
}

StandingsPayload _readPayload(Database db, int tournamentId) {
  final tournament = repo.getTournament(db, tournamentId)!;
  final groups = repo.getGroups(db, tournamentId);
  final snapshot = repo.getSnapshot(db, tournamentId)!;
  final rows = repo.readStandingRows(db, tournamentId);
  final usesGroups = _groupedFormats.contains(tournament['format']);

  final List<StandingsTable> tables;
  if (!usesGroups) {
    tables = [StandingsTable(null, null, [for (final r in rows) r.row])];
  } else {
    tables = [
      for (final g in groups)
        StandingsTable(g.id, g.name,
            [for (final r in rows) if (r.groupId == g.id) r.row]),
    ];
    final unassigned = [for (final r in rows) if (r.groupId == null) r.row];
    if (unassigned.isNotEmpty) tables.add(StandingsTable(null, null, unassigned));
  }

  final teamCount = rows.length;
  final counted = snapshot['counted_matches'] as int;
  return StandingsPayload(
    tournament: TournamentInfo(
      id: tournament['id'] as int,
      name: tournament['name'] as String,
      sport: tournament['sport'] as String,
      format: tournament['format'] as String,
      status: tournament['status'] as String,
      logoUrl: tournament['logo_url'] as String?,
      bannerUrl: tournament['banner_url'] as String?,
      usesGroups: usesGroups,
    ),
    groups: groups,
    tables: tables,
    summary: StandingsSummary(
      teamCount: teamCount,
      completedMatches: counted,
      hasTeams: teamCount > 0,
      hasCompletedMatches: counted > 0,
    ),
    generatedAt: snapshot['computed_at'] as String,
  );
}

/// Public read path. Reads the stored standings; if they have been invalidated (any input changed)
/// or never computed, recomputes first. Optional [groupId] narrows the tables to one group.
StandingsPayload getStandings(Database db, int tournamentId, {int? groupId}) {
  final tournament = repo.getTournament(db, tournamentId);
  if (tournament == null) throw Errors.tournamentNotFound(tournamentId);
  if (tournament['sport'] != 'football') {
    throw Errors.unsupportedSport(tournament['sport']);
  }

  var payload = repo.getSnapshot(db, tournamentId) != null
      ? _readPayload(db, tournamentId)
      : recalculateTournament(db, tournamentId); // re-checks inside a write lock

  if (groupId != null) {
    if (!payload.tournament.usesGroups) {
      throw Errors.validation('This tournament does not use groups.');
    }
    final matching = payload.tables.where((t) => t.groupId == groupId);
    if (matching.isEmpty) {
      throw Errors.validation('Unknown group for this tournament.', {'groupId': groupId});
    }
    payload = payload.withTables([matching.first]);
  }
  return payload;
}

class AuditReport {
  const AuditReport({
    required this.tournamentId,
    required this.hadSnapshot,
    required this.consistent,
    required this.differences,
    required this.skippedMatches,
    required this.countedMatches,
  });

  final int tournamentId;
  final bool hadSnapshot;
  final bool consistent;
  final List<Map<String, Object?>> differences;
  final List<SkippedMatch> skippedMatches;
  final int countedMatches;

  Map<String, Object?> toJson() => {
        'tournamentId': tournamentId,
        'hadSnapshot': hadSnapshot,
        'consistent': consistent,
        'differences': differences,
        'skippedMatches': [for (final s in skippedMatches) s.toJson()],
        'countedMatches': countedMatches,
      };
}

const List<String> _auditFields = [
  'position', 'mp', 'w', 'd', 'l', 'points', 'gf', 'ga', 'gd', 'winPct',
];

Object _field(StandingRow r, String f) => switch (f) {
      'position' => r.position,
      'mp' => r.mp,
      'w' => r.w,
      'd' => r.d,
      'l' => r.l,
      'points' => r.points,
      'gf' => r.gf,
      'ga' => r.ga,
      'gd' => r.gd,
      'winPct' => r.winPct,
      _ => throw ArgumentError('Unknown field $f'),
    };

/// Admin diagnostic: compare what is stored against a fresh computation, without writing anything.
AuditReport auditTournament(Database db, int tournamentId) {
  final fresh = computeTables(db, tournamentId);
  final hadSnapshot = repo.getSnapshot(db, tournamentId) != null;
  final stored = hadSnapshot ? repo.readStandingRows(db, tournamentId) : <repo.StoredStanding>[];
  String key(int? groupId, int teamId) => '${groupId ?? 'none'}:$teamId';
  final storedMap = {for (final s in stored) key(s.groupId, s.row.teamId): s.row};

  final differences = <Map<String, Object?>>[];
  final freshKeys = <String>{};
  for (final table in fresh.tables) {
    for (final row in table.rows) {
      final k = key(table.groupId, row.teamId);
      freshKeys.add(k);
      final s = storedMap[k];
      if (s == null) {
        differences.add({'teamId': row.teamId, 'issue': 'missing_from_stored'});
        continue;
      }
      for (final f in _auditFields) {
        final a = _field(s, f);
        final b = _field(row, f);
        if (a != b) {
          differences.add({'teamId': row.teamId, 'field': f, 'stored': a, 'expected': b});
        }
      }
    }
  }
  for (final k in storedMap.keys) {
    if (!freshKeys.contains(k)) differences.add({'key': k, 'issue': 'unexpected_in_stored'});
  }
  return AuditReport(
    tournamentId: tournamentId,
    hadSnapshot: hadSnapshot,
    consistent: differences.isEmpty,
    differences: differences,
    skippedMatches: fresh.skipped,
    countedMatches: fresh.countedMatches,
  );
}
