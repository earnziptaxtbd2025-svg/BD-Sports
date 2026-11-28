import 'package:bd_sports/features/fixture/fixture.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fixture_test_support.dart';

void main() {
  FixturePlan league(int n, RoundRobinType type) =>
      generate(n, cfg(FixtureFormat.league, roundRobin: type));

  for (final n in <int>[4, 6, 8, 16]) {
    test('single round-robin, $n teams', () {
      final plan = league(n, RoundRobinType.single);
      expect(plan.fixture.totalMatches, n * (n - 1) ~/ 2);
      expect(plan.rounds.length, n - 1);
      expect(plan.rounds.every((r) => r.matches.length == n ~/ 2), isTrue);
      expect(plan.rounds.every((r) => r.byeTeamIds.isEmpty), isTrue);
      expect(FixtureValidator.validate(plan), isEmpty);
    });

    test('double round-robin, $n teams', () {
      final plan = league(n, RoundRobinType.double);
      expect(plan.fixture.totalMatches, n * (n - 1));
      expect(plan.rounds.length, 2 * (n - 1));
      expect(FixtureValidator.validate(plan), isEmpty);
    });
  }

  for (final n in <int>[5, 7, 9]) {
    test('odd team count $n uses one bye per round', () {
      final plan = league(n, RoundRobinType.single);
      expect(plan.fixture.totalMatches, n * (n - 1) ~/ 2);
      expect(plan.rounds.length, n);
      for (final round in plan.rounds) {
        expect(round.byeTeamIds.length, 1);
        expect(round.matches.length, (n - 1) ~/ 2);
      }
      // Every team rests exactly once.
      final rests = plan.rounds.expand((r) => r.byeTeamIds).toList();
      expect(rests.toSet().length, n);
      expect(FixtureValidator.validate(plan), isEmpty);
    });
  }

  test('no team plays twice in one round', () {
    for (final n in <int>[5, 8, 11]) {
      final plan = league(n, RoundRobinType.double);
      for (final round in plan.rounds) {
        final used = <String>[
          for (final m in round.matches) ...<String>[m.teamAId!, m.teamBId!],
          ...round.byeTeamIds,
        ];
        expect(used.toSet().length, used.length);
      }
    }
  });

  test('every team gets the correct number of fixtures', () {
    final plan = league(7, RoundRobinType.double);
    final counts = <String, int>{};
    for (final m in plan.allMatches) {
      counts[m.teamAId!] = (counts[m.teamAId!] ?? 0) + 1;
      counts[m.teamBId!] = (counts[m.teamBId!] ?? 0) + 1;
    }
    expect(counts.length, 7);
    expect(counts.values.every((c) => c == 12), isTrue);
  });

  test('double round-robin repeats each pairing once with reversed home/away', () {
    final plan = league(6, RoundRobinType.double);
    final ordered = <String>{};
    for (final m in plan.allMatches) {
      expect(ordered.add('${m.teamAId}>${m.teamBId}'), isTrue);
    }
    expect(ordered.length, 30);
  });

  test('same input gives the same fixture', () {
    expect(league(9, RoundRobinType.double), league(9, RoundRobinType.double));
  });
}
