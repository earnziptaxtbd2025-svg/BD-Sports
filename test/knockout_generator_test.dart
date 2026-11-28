import 'package:bd_sports/features/fixture/fixture.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fixture_test_support.dart';

void main() {
  const expected = <int, List<int>>{
    8: <int>[4, 2, 1],
    16: <int>[8, 4, 2, 1],
    32: <int>[16, 8, 4, 2, 1],
  };

  for (final entry in expected.entries) {
    final n = entry.key;
    group('$n teams', () {
      final plan = generate(n, cfg(FixtureFormat.knockout));

      test('match and round counts', () {
        expect(plan.fixture.totalMatches, n - 1);
        expect(plan.rounds.map((r) => r.matches.length).toList(), entry.value);
        expect(plan.fixture.totalRounds, entry.value.length);
      });

      test('round names', () {
        final names = plan.rounds.map((r) => r.name).toList();
        expect(names.last, 'final');
        expect(names[names.length - 2], 'semi_final');
        if (n >= 8) expect(names[names.length - 3], 'quarter_final');
        if (n >= 16) expect(names[names.length - 4], 'round_of_16');
        if (n == 32) expect(names.first, 'round_of_32');
      });

      test('bracket links point to the next round and back', () {
        final byId = {for (final m in plan.allMatches) m.id: m};
        for (var r = 0; r < plan.rounds.length - 1; r++) {
          for (var i = 0; i < plan.rounds[r].matches.length; i++) {
            final m = plan.rounds[r].matches[i];
            final next = byId[m.winnerNextMatchId]!;
            expect(next, plan.rounds[r + 1].matches[i ~/ 2]);
            final slot = i.isEven ? next.teamASource : next.teamBSource;
            expect(slot, TeamSource.winnerOf(m.id));
            expect(m.loserNextMatchId, isNull);
          }
        }
        expect(plan.rounds.last.matches.single.winnerNextMatchId, isNull);
      });

      test('first round uses every team exactly once, later slots are empty', () {
        final ids = <String>[
          for (final m in plan.rounds.first.matches) ...<String?>[m.teamAId, m.teamBId].whereType<String>(),
        ];
        expect(ids.toSet().length, n);
        expect(ids.length, n);
        for (final round in plan.rounds.skip(1)) {
          for (final m in round.matches) {
            expect(m.teamAId, isNull);
            expect(m.teamBId, isNull);
          }
        }
      });

      test('passes the validator and is deterministic', () {
        expect(FixtureValidator.validate(plan), isEmpty);
        expect(generate(n, cfg(FixtureFormat.knockout)), plan);
      });
    });
  }

  test('automatic arrangement keeps the top two seeds apart until the final', () {
    final arranged = TeamArranger.automatic(makeTeams(8), FixtureFormat.knockout);
    expect(arranged.map((t) => t.teamId).toList(),
        <String>['t1', 't8', 't4', 't5', 't2', 't7', 't3', 't6']);
  });

  test('manual arrangement controls the first-round pairings', () {
    final teams = TeamArranger.swap(makeTeams(8), 1, 2);
    final plan = generate(8, cfg(FixtureFormat.knockout), teams: teams);
    final first = plan.rounds.first.matches.first;
    expect(<String?>[first.teamAId, first.teamBId], <String>['t1', 't3']);
  });
}
