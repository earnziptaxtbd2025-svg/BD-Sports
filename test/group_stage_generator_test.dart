import 'package:bd_sports/features/fixture/fixture.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fixture_test_support.dart';

void main() {
  FixtureConfiguration groups(int g, {RoundRobinType rr = RoundRobinType.single}) =>
      cfg(FixtureFormat.groupStage, groups: g, roundRobin: rr);

  test('creates groups named A, B, C, D', () {
    final plan = generate(16, groups(4));
    expect(plan.groups.map((g) => g.name).toList(), <String>['A', 'B', 'C', 'D']);
    expect(plan.groups.map((g) => g.groupOrder).toList(), <int>[1, 2, 3, 4]);
  });

  test('even distribution: 16 teams in 4 groups -> 4 each, 6 matches each', () {
    final plan = generate(16, groups(4));
    expect(plan.groups.map((g) => g.teamIds.length), everyElement(4));
    for (final group in plan.groups) {
      expect(plan.allMatches.where((m) => m.groupId == group.id).length, 6);
    }
    expect(plan.fixture.totalMatches, 24);
    expect(FixtureValidator.validate(plan), isEmpty);
  });

  test('uneven distribution: 10 teams in 3 groups -> 4, 3, 3', () {
    expect(GroupDistribution.sizes(10, 3), <int>[4, 3, 3]);
    final plan = generate(10, groups(3));
    expect(plan.groups.map((g) => g.teamIds.length).toList(), <int>[4, 3, 3]);
    expect(plan.fixture.totalMatches, 6 + 3 + 3);
    // 3-team groups rest one team every matchday.
    expect(plan.rounds.first.byeTeamIds.length, 2);
    expect(FixtureValidator.validate(plan), isEmpty);
  });

  test('snake distribution spreads the top seeds', () {
    final result = GroupDistribution.distribute(
      <String>[for (var i = 1; i <= 8; i++) 't$i'], 4);
    expect(result, <List<String>>[
      <String>['t1', 't8'], <String>['t2', 't7'],
      <String>['t3', 't6'], <String>['t4', 't5'],
    ]);
  });

  test('no team is in two groups and none is missing', () {
    for (final n in <int>[8, 9, 13, 20, 31]) {
      final plan = generate(n, groups(4));
      final all = plan.groups.expand((g) => g.teamIds).toList();
      expect(all.toSet().length, n);
      expect(all.length, n);
      expect(plan.teams.every((t) => t.groupId != null), isTrue);
    }
  });

  test('double round-robin inside groups doubles the matches', () {
    final plan = generate(8, groups(2, rr: RoundRobinType.double));
    expect(plan.fixture.totalMatches, 2 * (4 * 3));
    expect(FixtureValidator.validate(plan), isEmpty);
  });

  test('a round never repeats a team across groups', () {
    final plan = generate(20, groups(4));
    for (final round in plan.rounds) {
      final used = <String>[
        for (final m in round.matches) ...<String>[m.teamAId!, m.teamBId!],
        ...round.byeTeamIds,
      ];
      expect(used.toSet().length, used.length);
    }
  });

  test('manual group assignment is used as given', () {
    final manual = <List<String>>[
      <String>['t1', 't2', 't3'],
      <String>['t4', 't5', 't6', 't7', 't8'],
    ];
    final plan = generate(8, groups(2), groups: manual);
    expect(plan.groups.map((g) => g.teamIds).toList(), manual);
    expect(plan.fixture.totalMatches, 3 + 10);
    expect(FixtureValidator.validate(plan), isEmpty);
  });

  test('invalid manual assignment is rejected', () {
    expect(
      () => generate(8, groups(2), groups: <List<String>>[
        <String>['t1', 't2', 't3', 't4', 't5'],
        <String>['t5', 't6', 't7'],
      ]),
      throwsA(isA<FixtureGenerationException>()),
    );
  });
}
