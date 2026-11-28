/// Football points-table calculation engine.
///
/// Pure and deterministic: no database, clock or network access. Everything is derived from the
/// inputs, so the same inputs always give the same table (this is what makes recalculation safe
/// to repeat and edits/reverts trivially correct).
library;

const int engineVersion = 1;
const int maxGoals = 99;
const List<String> formats = ['league', 'group', 'group_knockout'];

abstract final class Points {
  static const int win = 3;
  static const int draw = 1;
  static const int loss = 0;
}

/// A registered team as seen by the engine. Only `status == 'approved'` teams are ranked.
class EngineTeam {
  const EngineTeam({
    required this.teamId,
    required this.name,
    this.logoUrl,
    this.groupId,
    required this.status,
  });

  final int teamId;
  final String name;
  final String? logoUrl;
  final int? groupId;
  final String status;
}

/// A match with its (optional) result. Goals and [isFinal] are deliberately `Object?`
/// because they come straight from storage/clients: anything that is not a whole number
/// in 0..99 (or a final flag of `true`/`1`) is skipped, never trusted.
class EngineMatch {
  const EngineMatch({
    required this.id,
    required this.sport,
    required this.status,
    this.groupId,
    required this.homeTeamId,
    required this.awayTeamId,
    this.homeGoals,
    this.awayGoals,
    this.isFinal,
  });

  final int id;
  final String sport;
  final String status;
  final int? groupId;
  final int homeTeamId;
  final int awayTeamId;
  final Object? homeGoals;
  final Object? awayGoals;
  final Object? isFinal;
}

class GroupInfo {
  const GroupInfo(this.id, this.name);

  final int id;
  final String name;

  Map<String, Object?> toJson() => {'id': id, 'name': name};
}

class SkippedMatch {
  const SkippedMatch(this.matchId, this.reason);

  final int matchId;
  final String reason;

  Map<String, Object?> toJson() => {'matchId': matchId, 'reason': reason};
}

/// Anything that can be ranked: points, goal difference, goals for, plus name/id for stable order.
abstract interface class Rankable {
  int get teamId;
  String get teamName;
  int get points;
  int get gd;
  int get gf;
}

/// One line of a points table.
class StandingRow implements Rankable {
  const StandingRow({
    required this.position,
    required this.tied,
    required this.teamId,
    required this.teamName,
    this.logoUrl,
    required this.mp,
    required this.w,
    required this.d,
    required this.l,
    required this.points,
    required this.gf,
    required this.ga,
    required this.gd,
    required this.winPct,
  });

  final int position;
  final bool tied;
  @override
  final int teamId;
  @override
  final String teamName;
  final String? logoUrl;
  final int mp;
  final int w;
  final int d;
  final int l;
  @override
  final int points;
  @override
  final int gf;
  final int ga;
  @override
  final int gd;
  final double winPct;

  /// [teamUrl] (when given) adds a `teamUrl` key, mirroring the HTTP payload.
  Map<String, Object?> toJson({String? Function(int teamId)? teamUrl}) => {
        'position': position,
        'tied': tied,
        'teamId': teamId,
        'teamName': teamName,
        'logoUrl': logoUrl,
        'mp': mp,
        'w': w,
        'd': d,
        'l': l,
        'points': points,
        'gf': gf,
        'ga': ga,
        'gd': gd,
        'winPct': winPct,
        if (teamUrl != null) 'teamUrl': teamUrl(teamId),
      };
}

class StandingsTable {
  const StandingsTable(this.groupId, this.groupName, this.rows);

  final int? groupId;
  final String? groupName;
  final List<StandingRow> rows;

  Map<String, Object?> toJson({String? Function(int teamId)? teamUrl}) => {
        'groupId': groupId,
        'groupName': groupName,
        'rows': [for (final r in rows) r.toJson(teamUrl: teamUrl)],
      };
}

class EngineResult {
  const EngineResult(this.tables, this.skipped, this.countedMatches);

  final List<StandingsTable> tables;
  final List<SkippedMatch> skipped;
  final int countedMatches;
}

/// True for a whole number from 0 to [maxGoals]. Strings, null, NaN, fractions and
/// out-of-range numbers are all invalid.
bool isValidGoals(Object? n) {
  if (n is int) return n >= 0 && n <= maxGoals;
  if (n is double) {
    return n.isFinite && n == n.truncateToDouble() && n >= 0 && n <= maxGoals;
  }
  return false;
}

/// Convert a value that already passed [isValidGoals] to an int.
int goalsToInt(Object n) => (n as num).toInt();

/// WIN % = W / MP * 100, one decimal place; 0 when no matches have been played.
double winPercentage(int wins, int matchesPlayed) {
  if (matchesPlayed == 0) return 0;
  return (wins / matchesPlayed * 1000).round() / 10;
}

class _Record implements Rankable {
  _Record(EngineTeam team)
      : teamId = team.teamId,
        teamName =
            team.name.trim().isEmpty ? 'Unnamed team' : team.name.trim(),
        logoUrl = team.logoUrl,
        groupId = team.groupId;

  @override
  final int teamId;
  @override
  final String teamName;
  final String? logoUrl;
  int? groupId;
  int mp = 0, w = 0, d = 0, l = 0, ga = 0;
  @override
  int points = 0, gf = 0, gd = 0;
  double winPct = 0;

  void applyScore(int goalsFor, int goalsAgainst) {
    mp += 1;
    gf += goalsFor;
    ga += goalsAgainst;
    if (goalsFor > goalsAgainst) {
      w += 1;
    } else if (goalsFor == goalsAgainst) {
      d += 1;
    } else {
      l += 1;
    }
  }

  void finalizeRecord() {
    points = w * Points.win + d * Points.draw + l * Points.loss;
    gd = gf - ga;
    winPct = winPercentage(w, mp);
  }
}

/// A [Rankable] together with its computed position.
class RankedEntry<T extends Rankable> {
  const RankedEntry(this.record, this.position, this.tied);

  final T record;
  final int position;
  final bool tied;
}

/// Name order used only to keep the display order of tied teams stable:
/// case-insensitive first, lowercase before uppercase on a case-only tie
/// (approximates `localeCompare(..., 'en')`; Dart core has no ICU collation).
int compareNames(String a, String b) {
  final c = a.toLowerCase().compareTo(b.toLowerCase());
  if (c != 0) return c;
  return -a.compareTo(b);
}

/// Rank records by PTS desc, GD desc, GF desc. Teams equal on all three share a position
/// (standard competition ranking: 1, 2, 2, 4) and are flagged `tied`; no extra tiebreaker is invented.
/// Alphabetical order is used only to keep the *display order* of tied teams stable.
List<RankedEntry<T>> rankRecords<T extends Rankable>(Iterable<T> records) {
  final sorted = [...records]..sort((a, b) {
      var c = b.points.compareTo(a.points);
      if (c != 0) return c;
      c = b.gd.compareTo(a.gd);
      if (c != 0) return c;
      c = b.gf.compareTo(a.gf);
      if (c != 0) return c;
      c = compareNames(a.teamName, b.teamName);
      if (c != 0) return c;
      return a.teamId.compareTo(b.teamId);
    });
  bool sameRank(T a, T b) => a.points == b.points && a.gd == b.gd && a.gf == b.gf;

  final n = sorted.length;
  final positions = List<int>.filled(n, 0);
  for (var i = 0; i < n; i++) {
    positions[i] = (i > 0 && sameRank(sorted[i - 1], sorted[i])) ? positions[i - 1] : i + 1;
  }
  return [
    for (var i = 0; i < n; i++)
      RankedEntry<T>(
        sorted[i],
        positions[i],
        (i > 0 && positions[i] == positions[i - 1]) ||
            (i < n - 1 && positions[i] == positions[i + 1]),
      ),
  ];
}

/// Calculate football standings.
///
/// A match counts only if ALL of these hold: football, status 'completed', has a final result with
/// valid integer goals, both teams are approved participants, it has not been seen before (same id),
/// and (group formats) it is a group match whose group matches both teams' group.
/// Everything else is reported in `skipped` with a reason and never touches the table.
EngineResult calculateStandings({
  required String format,
  List<GroupInfo> groups = const [],
  required List<EngineTeam> teams,
  required List<EngineMatch> matches,
}) {
  if (!formats.contains(format)) {
    throw ArgumentError('Unsupported tournament format: $format');
  }
  final grouped = format != 'league';

  final records = <int, _Record>{};
  for (final team in teams.where((t) => t.status == 'approved')) {
    if (records.containsKey(team.teamId)) continue; // a team can only appear once per tournament
    final rec = _Record(team);
    if (!grouped) rec.groupId = null; // league: one common table
    records[team.teamId] = rec;
  }

  final skipped = <SkippedMatch>[];
  final seen = <int>{};
  var countedMatches = 0;

  for (final m in matches) {
    void skip(String reason) => skipped.add(SkippedMatch(m.id, reason));

    if (seen.contains(m.id)) {
      skip('duplicate_match');
      continue;
    }
    seen.add(m.id);

    if (m.sport != 'football') {
      skip('not_football');
      continue;
    }
    if (m.status != 'completed') {
      skip('not_completed');
      continue;
    }
    if (!(m.isFinal == true || m.isFinal == 1)) {
      skip('no_final_result');
      continue;
    }
    if (!isValidGoals(m.homeGoals) || !isValidGoals(m.awayGoals)) {
      skip('invalid_score');
      continue;
    }
    if (m.homeTeamId == m.awayTeamId) {
      skip('same_team');
      continue;
    }

    final home = records[m.homeTeamId];
    final away = records[m.awayTeamId];
    if (home == null || away == null) {
      skip('team_not_in_tournament');
      continue;
    }

    if (grouped) {
      if (m.groupId == null) {
        skip('not_a_group_match');
        continue;
      }
      if (home.groupId != m.groupId || away.groupId != m.groupId) {
        skip('group_mismatch');
        continue;
      }
    }

    final homeGoals = goalsToInt(m.homeGoals!);
    final awayGoals = goalsToInt(m.awayGoals!);
    home.applyScore(homeGoals, awayGoals);
    away.applyScore(awayGoals, homeGoals);
    countedMatches += 1;
  }

  final finalized = records.values.toList();
  for (final r in finalized) {
    r.finalizeRecord();
  }

  final buckets = <({int? groupId, String? groupName, List<_Record> members})>[];
  if (!grouped) {
    buckets.add((groupId: null, groupName: null, members: finalized));
  } else {
    for (final g in groups) {
      buckets.add((
        groupId: g.id,
        groupName: g.name,
        members: finalized.where((r) => r.groupId == g.id).toList(),
      ));
    }
    final unassigned = finalized.where((r) => r.groupId == null).toList();
    if (unassigned.isNotEmpty) {
      buckets.add((groupId: null, groupName: null, members: unassigned));
    }
  }

  final tables = [
    for (final b in buckets)
      StandingsTable(b.groupId, b.groupName, [
        for (final e in rankRecords(b.members))
          StandingRow(
            position: e.position,
            tied: e.tied,
            teamId: e.record.teamId,
            teamName: e.record.teamName,
            logoUrl: e.record.logoUrl,
            mp: e.record.mp,
            w: e.record.w,
            d: e.record.d,
            l: e.record.l,
            points: e.record.points,
            gf: e.record.gf,
            ga: e.record.ga,
            gd: e.record.gd,
            winPct: e.record.winPct,
          ),
      ]),
  ];
  return EngineResult(tables, skipped, countedMatches);
}
