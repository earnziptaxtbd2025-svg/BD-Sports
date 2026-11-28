import '../domain/standings_models.dart';

/// Football points table calculation (Step 1.10).
///
/// Pure and deterministic: no clock, no network, no storage. The same input always gives
/// the same table, so recalculating after a result is edited or removed is always correct.
///
/// Rules (the roadmap and the reference engine agree):
/// * Win 3 points, draw 1, loss 0.
/// * Ranked by points, then goal difference, then goals scored. Teams equal on all three
///   share a position (1, 2, 2, 4) and are marked as tied. No other tiebreaker is invented;
///   the order inside a tie is only name order, to keep the screen stable.
/// * A match counts only when it is football, completed, has a saved final result with
///   valid goals, both teams are approved teams of the tournament, it was not seen before,
///   and (group formats) it is a group match of the group both teams belong to.
abstract final class FootballStandingsEngine {
  static const int winPoints = 3;
  static const int drawPoints = 1;
  static const int lossPoints = 0;
  static const int maxGoals = 99;

  static bool isValidGoals(int? goals) =>
      goals != null && goals >= 0 && goals <= maxGoals;

  /// W / MP x 100, one decimal place; 0 when no match has been played.
  static double winPercentage(int wins, int matchesPlayed) {
    if (matchesPlayed == 0) return 0;
    return ((wins / matchesPlayed) * 1000).round() / 10;
  }

  static StandingsResult calculate({
    required StandingsFormat format,
    List<StandingsGroup> groups = const <StandingsGroup>[],
    required List<StandingsTeam> teams,
    required List<StandingsMatch> matches,
  }) {
    final bool grouped = format.isGrouped;

    final Map<String, _Record> records = <String, _Record>{};
    for (final StandingsTeam team in teams) {
      if (!team.isApproved) continue;
      if (records.containsKey(team.teamId)) continue; // one place per team
      records[team.teamId] =
          _Record(team, grouped ? team.groupId : null);
    }

    final List<SkippedMatch> skipped = <SkippedMatch>[];
    final Set<String> seen = <String>{};
    int counted = 0;

    for (final StandingsMatch m in matches) {
      void skip(SkipReason reason) =>
          skipped.add(SkippedMatch(matchId: m.id, reason: reason));

      if (!seen.add(m.id)) {
        skip(SkipReason.duplicateMatch);
        continue;
      }
      if (!m.isFootball) {
        skip(SkipReason.notFootball);
        continue;
      }
      if (!m.isCompleted) {
        skip(SkipReason.notCompleted);
        continue;
      }
      if (!m.hasFinalResult) {
        skip(SkipReason.noFinalResult);
        continue;
      }
      final int? homeGoals = m.homeGoals;
      final int? awayGoals = m.awayGoals;
      if (!isValidGoals(homeGoals) || !isValidGoals(awayGoals)) {
        skip(SkipReason.invalidScore);
        continue;
      }
      if (m.homeTeamId != null && m.homeTeamId == m.awayTeamId) {
        skip(SkipReason.sameTeam);
        continue;
      }
      final _Record? home = m.homeTeamId == null ? null : records[m.homeTeamId];
      final _Record? away = m.awayTeamId == null ? null : records[m.awayTeamId];
      if (home == null || away == null) {
        skip(SkipReason.teamNotInTournament);
        continue;
      }
      if (grouped) {
        if (m.groupId == null) {
          skip(SkipReason.notAGroupMatch);
          continue;
        }
        if (home.groupId != m.groupId || away.groupId != m.groupId) {
          skip(SkipReason.groupMismatch);
          continue;
        }
      }
      home.apply(homeGoals!, awayGoals!);
      away.apply(awayGoals, homeGoals);
      counted += 1;
    }

    final List<_Record> all = records.values.toList();
    final List<StandingsTable> tables = <StandingsTable>[];
    if (!grouped) {
      tables.add(
        StandingsTable(groupId: null, groupName: null, rows: _rank(all)),
      );
    } else {
      final Set<String> known = groups.map((g) => g.id).toSet();
      for (final StandingsGroup group in groups) {
        tables.add(
          StandingsTable(
            groupId: group.id,
            groupName: group.name,
            rows: _rank(all.where((r) => r.groupId == group.id).toList()),
          ),
        );
      }
      // A team without a group (or with an unknown one) is still shown, never dropped.
      final List<_Record> unassigned = all
          .where((r) => r.groupId == null || !known.contains(r.groupId))
          .toList();
      if (unassigned.isNotEmpty) {
        tables.add(
          StandingsTable(
            groupId: null,
            groupName: null,
            rows: _rank(unassigned),
          ),
        );
      }
    }

    return StandingsResult(
      tables: tables,
      skipped: skipped,
      countedMatches: counted,
    );
  }

  static List<StandingRow> _rank(List<_Record> records) {
    final List<_Record> sorted = List<_Record>.of(records)
      ..sort((a, b) {
        final int byPoints = b.points.compareTo(a.points);
        if (byPoints != 0) return byPoints;
        final int byGd = b.gd.compareTo(a.gd);
        if (byGd != 0) return byGd;
        final int byGf = b.gf.compareTo(a.gf);
        if (byGf != 0) return byGf;
        final int byName =
            a.name.toLowerCase().compareTo(b.name.toLowerCase());
        if (byName != 0) return byName;
        return a.team.teamId.compareTo(b.team.teamId);
      });

    bool sameRank(_Record a, _Record b) =>
        a.points == b.points && a.gd == b.gd && a.gf == b.gf;

    final List<int> positions = <int>[];
    for (int i = 0; i < sorted.length; i++) {
      positions.add(
        i > 0 && sameRank(sorted[i - 1], sorted[i]) ? positions[i - 1] : i + 1,
      );
    }

    return <StandingRow>[
      for (int i = 0; i < sorted.length; i++)
        StandingRow(
          position: positions[i],
          tied: (i > 0 && positions[i] == positions[i - 1]) ||
              (i < sorted.length - 1 && positions[i] == positions[i + 1]),
          teamId: sorted[i].team.teamId,
          teamName: sorted[i].name,
          logoUrl: sorted[i].team.logoUrl,
          mp: sorted[i].mp,
          w: sorted[i].w,
          d: sorted[i].d,
          l: sorted[i].l,
          points: sorted[i].points,
          gf: sorted[i].gf,
          ga: sorted[i].ga,
          gd: sorted[i].gd,
          winPct: winPercentage(sorted[i].w, sorted[i].mp),
        ),
    ];
  }
}

class _Record {
  _Record(this.team, this.groupId);

  final StandingsTeam team;
  final String? groupId;
  int mp = 0;
  int w = 0;
  int d = 0;
  int l = 0;
  int gf = 0;
  int ga = 0;

  String get name =>
      team.name.trim().isEmpty ? 'Unnamed team' : team.name.trim();

  int get points =>
      w * FootballStandingsEngine.winPoints +
      d * FootballStandingsEngine.drawPoints +
      l * FootballStandingsEngine.lossPoints;

  int get gd => gf - ga;

  void apply(int goalsFor, int goalsAgainst) {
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
}
