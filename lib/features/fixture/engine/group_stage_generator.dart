import '../domain/fixture_enums.dart';
import '../domain/team_source.dart';
import 'league_generator.dart';
import 'seeding.dart';

/// Splits an ordered team list into groups.
abstract final class GroupDistribution {
  /// Group sizes as even as possible: the first `n % groups` groups get one
  /// extra team. Example: 10 teams, 3 groups -> [4, 3, 3].
  static List<int> sizes(int teamCount, int groupCount) {
    final base = teamCount ~/ groupCount;
    final extra = teamCount % groupCount;
    return <int>[for (var g = 0; g < groupCount; g++) base + (g < extra ? 1 : 0)];
  }

  /// Deterministic snake distribution over the given order, so the strongest
  /// seeds are spread out: 1..g left-to-right, then g..1 right-to-left, and so
  /// on, skipping groups that are already full.
  static List<List<String>> distribute(List<String> orderedTeamIds, int groupCount) {
    final capacity = sizes(orderedTeamIds.length, groupCount);
    final groups = List<List<String>>.generate(groupCount, (_) => <String>[]);
    var cursor = 0;
    for (final id in orderedTeamIds) {
      while (true) {
        final row = cursor ~/ groupCount;
        final col = cursor % groupCount;
        final index = row.isEven ? col : groupCount - 1 - col;
        cursor++;
        if (groups[index].length < capacity[index]) {
          groups[index].add(id);
          break;
        }
      }
    }
    return groups;
  }
}

/// Round-robin inside every group. Round k holds matchday k of every group,
/// so a team never appears twice in one round.
abstract final class GroupStageGenerator {
  static List<RoundDraft> draft({
    required String fixtureId,
    required List<List<String>> groups,
    required RoundRobinType roundRobin,
    int startRound = 1,
    int startMatch = 1,
  }) {
    final schedules = <List<RoundRobinRound>>[
      for (final group in groups) RoundRobin.schedule(group, roundRobin),
    ];
    var matchdays = 0;
    for (final s in schedules) {
      if (s.length > matchdays) matchdays = s.length;
    }

    final rounds = <RoundDraft>[];
    var matchNumber = startMatch;
    for (var day = 0; day < matchdays; day++) {
      final round = RoundDraft(
        startRound + day,
        'matchday_${day + 1}',
        FixtureStage.group,
      );
      var order = 0;
      for (var g = 0; g < groups.length; g++) {
        if (day >= schedules[g].length) continue;
        final groupId = FixtureIds.group(fixtureId, g + 1);
        final scheduled = schedules[g][day];
        round.byeTeamIds.addAll(scheduled.byes);
        for (final pair in scheduled.pairs) {
          round.matches.add(
            MatchDraft(matchNumber++, order++, BracketType.none)
              ..a = TeamSource.team(pair.home)
              ..b = TeamSource.team(pair.away)
              ..groupId = groupId,
          );
        }
      }
      rounds.add(round);
    }
    return rounds;
  }
}
