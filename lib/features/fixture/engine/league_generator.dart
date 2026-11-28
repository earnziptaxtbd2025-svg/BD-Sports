import '../domain/fixture_enums.dart';
import '../domain/team_source.dart';
import 'seeding.dart';

typedef RoundRobinPair = ({String home, String away});

class RoundRobinRound {
  const RoundRobinRound(this.pairs, this.byes);

  final List<RoundRobinPair> pairs;

  /// Teams resting this round (only when the team count is odd).
  final List<String> byes;
}

/// Round-robin scheduling with the circle method.
abstract final class RoundRobin {
  /// Rounds for [teamIds] (order = arrangement). Odd counts get one bye per
  /// round. Double round-robin repeats every round with home/away swapped.
  static List<RoundRobinRound> schedule(
    List<String> teamIds,
    RoundRobinType type,
  ) {
    if (teamIds.length < 2) return const <RoundRobinRound>[];
    final ring = List<String?>.of(teamIds);
    if (ring.length.isOdd) ring.add(null);
    final size = ring.length;

    final first = <RoundRobinRound>[];
    var rotation = List<String?>.of(ring);
    for (var r = 0; r < size - 1; r++) {
      final pairs = <RoundRobinPair>[];
      final byes = <String>[];
      for (var i = 0; i < size ~/ 2; i++) {
        final a = rotation[i];
        final b = rotation[size - 1 - i];
        if (a == null || b == null) {
          final resting = a ?? b;
          if (resting != null) byes.add(resting);
          continue;
        }
        pairs.add((r + i).isOdd ? (home: b, away: a) : (home: a, away: b));
      }
      first.add(RoundRobinRound(pairs, byes));
      rotation = <String?>[
        rotation.first,
        rotation.last,
        ...rotation.sublist(1, size - 1),
      ];
    }
    if (type == RoundRobinType.single) return first;

    return <RoundRobinRound>[
      ...first,
      for (final round in first)
        RoundRobinRound(
          <RoundRobinPair>[
            for (final p in round.pairs) (home: p.away, away: p.home),
          ],
          round.byes,
        ),
    ];
  }
}

abstract final class LeagueGenerator {
  static List<RoundDraft> draft({
    required String fixtureId,
    required List<String> teamIds,
    required RoundRobinType roundRobin,
  }) {
    final rounds = <RoundDraft>[];
    var matchNumber = 1;
    final schedule = RoundRobin.schedule(teamIds, roundRobin);
    for (var r = 0; r < schedule.length; r++) {
      final round = RoundDraft(r + 1, 'matchday_${r + 1}', FixtureStage.league)
        ..byeTeamIds.addAll(schedule[r].byes);
      for (var i = 0; i < schedule[r].pairs.length; i++) {
        final pair = schedule[r].pairs[i];
        round.matches.add(
          MatchDraft(matchNumber++, i, BracketType.none)
            ..a = TeamSource.team(pair.home)
            ..b = TeamSource.team(pair.away),
        );
      }
      rounds.add(round);
    }
    return rounds;
  }
}
