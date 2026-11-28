import 'package:bd_sports/features/fixture/fixture.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fixture_test_support.dart';

void main() {
  FixtureConfiguration gk(int g, int q) =>
      cfg(FixtureFormat.groupKnockout, groups: g, qualifiers: q);

  group('16 teams, 4 groups, 2 qualify', () {
    final plan = generate(16, gk(4, 2));
    final knockout = plan.allMatches.where((m) => m.groupId == null).toList();

    test('group stage then knockout', () {
      expect(plan.groups.length, 4);
      expect(plan.fixture.totalMatches, 24 + 7);
      final sections = FixturePreviewBuilder.build(plan).sections;
      expect(sections.map((s) => s.stage).toList(),
          <FixtureStage>[FixtureStage.group, FixtureStage.knockout]);
      expect(sections.last.rounds.map((r) => r.name).toList(),
          <String>['quarter_final', 'semi_final', 'final']);
    });

    test('knockout has exactly 8 qualification placeholders and no teams', () {
      expect(knockout.length, 7);
      final placeholders = <TeamSource>{
        for (final m in plan.rounds.firstWhere((r) => r.name == 'quarter_final').matches)
          ...<TeamSource>[m.teamASource, m.teamBSource],
      };
      expect(placeholders.length, 8);
      expect(placeholders.every((s) => s.type == SourceType.groupPosition), isTrue);
      for (final m in knockout) {
        expect(m.teamAId, isNull);
        expect(m.teamBId, isNull);
      }
    });

    test('same-group teams cannot meet in the first knockout round', () {
      final first = plan.rounds.firstWhere((r) => r.name == 'quarter_final').matches;
      for (final m in first) {
        expect(m.teamASource.groupId, isNot(m.teamBSource.groupId));
      }
    });

    test('winners of one group meet runners-up of another', () {
      final first = plan.rounds.firstWhere((r) => r.name == 'quarter_final').matches;
      final pairs = first.map((m) => <int?>[m.teamASource.position, m.teamBSource.position]).toList();
      expect(pairs.every((p) => (p[0] == 1) != (p[1] == 1)), isTrue);
    });

    test('valid structure', () => expect(FixtureValidator.validate(plan), isEmpty));
  });

  test('1 qualifier from 4 groups gives a 4-slot bracket', () {
    final plan = generate(12, gk(4, 1));
    expect(plan.rounds.where((r) => r.stage == FixtureStage.knockout).length, 2);
    expect(FixtureValidator.validate(plan), isEmpty);
  });

  test('4 qualifiers from 2 groups gives an 8-slot bracket', () {
    final plan = generate(16, gk(2, 4));
    expect(plan.rounds.where((r) => r.stage == FixtureStage.knockout).length, 3);
  });

  test('invalid qualification configurations are rejected', () {
    for (final bad in <FixtureConfiguration>[
      gk(4, 3), // 12 slots is not a bracket
      gk(4, 4), // everyone qualifies
      cfg(FixtureFormat.groupKnockout, groups: 4),
      gk(3, 2), // 6 slots
    ]) {
      expect(() => generate(16, bad), throwsA(isA<FixtureGenerationException>()));
    }
  });

  test('knockout slot count always equals groups x qualifiers', () {
    for (final c in <List<int>>[
      <int>[8, 2, 2], <int>[8, 4, 1], <int>[16, 2, 4], <int>[32, 8, 2], <int>[24, 4, 2],
    ]) {
      final plan = generate(c[0], gk(c[1], c[2]));
      final knockout = plan.allMatches.where((m) => m.groupId == null).length;
      expect(knockout, c[1] * c[2] - 1);
    }
  });
}
