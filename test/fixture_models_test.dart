import 'dart:convert';

import 'package:bd_sports/features/fixture/fixture.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fixture_test_support.dart';

void main() {
  final formats = <FixtureFormat, FixtureConfiguration>{
    FixtureFormat.knockout: cfg(FixtureFormat.knockout),
    FixtureFormat.league: cfg(FixtureFormat.league, roundRobin: RoundRobinType.double),
    FixtureFormat.groupStage: cfg(FixtureFormat.groupStage, groups: 4),
    FixtureFormat.groupKnockout: cfg(FixtureFormat.groupKnockout, groups: 4, qualifiers: 2),
    FixtureFormat.doubleElimination: cfg(FixtureFormat.doubleElimination, reset: true),
  };

  for (final entry in formats.entries) {
    test('JSON round trip for ${entry.key.wire}', () {
      final plan = generate(16, entry.value);
      final text = jsonEncode(plan.toJson());
      final restored = FixturePlan.fromJson(jsonDecode(text));
      expect(restored, plan);
      expect(restored.hashCode, plan.hashCode);
      expect(jsonEncode(restored.toJson()), text);
    });
  }

  test('equality is value based', () {
    expect(const TeamSource.winnerOf('a'), const TeamSource.winnerOf('a'));
    expect(const TeamSource.winnerOf('a'), isNot(const TeamSource.loserOf('a')));
    expect(makeTeams(3).first, makeTeams(3).first);
  });

  group('damaged JSON', () {
    final good = generate(8, cfg(FixtureFormat.knockout)).toJson();

    Map<String, Object?> copy() => jsonDecode(jsonEncode(good)) as Map<String, Object?>;

    test('null and non-object input', () {
      expect(FixturePlan.tryFromJson(null), isNull);
      expect(FixturePlan.tryFromJson('nope'), isNull);
      expect(FixturePlan.tryFromJson(42), isNull);
      expect(FixturePlan.tryFromJson(<Object?>[]), isNull);
    });

    test('invalid format value', () {
      final json = copy();
      (json['fixture'] as Map<String, Object?>)['format'] = 'swiss';
      expect(FixturePlan.tryFromJson(json), isNull);
      expect(() => FixturePlan.fromJson(json), throwsA(isA<FixtureParseException>()));
    });

    test('configuration format must match fixture format', () {
      final json = copy();
      final configuration = (json['fixture'] as Map<String, Object?>)['configuration'] as Map<String, Object?>;
      configuration['format'] = 'league';
      expect(FixturePlan.tryFromJson(json), isNull);
    });

    test('null / wrong-typed required values', () {
      final json = copy();
      (json['fixture'] as Map<String, Object?>)['totalMatches'] = null;
      expect(FixturePlan.tryFromJson(json), isNull);
      final json2 = copy();
      (json2['fixture'] as Map<String, Object?>)['version'] = 'one';
      expect(FixturePlan.tryFromJson(json2), isNull);
      final json3 = copy();
      (json3['fixture'] as Map<String, Object?>)['createdAt'] = 'yesterday';
      expect(FixturePlan.tryFromJson(json3), isNull);
    });

    test('damaged nested team / match records', () {
      final json = copy();
      ((json['teams'] as List<Object?>).first as Map<String, Object?>)['teamId'] = '';
      expect(FixturePlan.tryFromJson(json), isNull);
      final json2 = copy();
      final round = (json2['rounds'] as List<Object?>).first as Map<String, Object?>;
      ((round['matches'] as List<Object?>).first as Map<String, Object?>)['teamASource'] = <String, Object?>{'type': 'ghost'};
      expect(FixturePlan.tryFromJson(json2), isNull);
    });

    test('optional values may be null', () {
      final json = copy();
      ((json['teams'] as List<Object?>).first as Map<String, Object?>)['logoPath'] = null;
      expect(FixturePlan.tryFromJson(json), isNotNull);
    });

    test('missing team references are caught by the validator', () {
      final plan = generate(8, cfg(FixtureFormat.knockout));
      final missing = FixturePlan(
        fixture: plan.fixture,
        teams: plan.teams.skip(1).toList(),
        groups: plan.groups,
        rounds: plan.rounds,
      );
      final codes = FixtureValidator.validate(missing).map((i) => i.code);
      expect(codes, contains(FixtureIssueCode.unknownTeam));
      expect(codes, contains(FixtureIssueCode.invalidFixture));
    });
  });

  test('a group position source needs a valid position', () {
    expect(() => TeamSource.fromJson(<String, Object?>{'type': 'group_position', 'groupId': 'g', 'position': 0}),
        throwsA(isA<FixtureParseException>()));
  });

  test('arrangement history supports undo and reset', () {
    var history = ArrangementHistory<List<String>>.start(<String>['a', 'b', 'c']);
    history = history.apply(TeamArranger.swap(history.current, 0, 2));
    history = history.apply(TeamArranger.move(history.current, 0, 1));
    expect(history.current, <String>['b', 'c', 'a']);
    history = history.undo();
    expect(history.current, <String>['c', 'b', 'a']);
    history = history.reset();
    expect(history.current, <String>['a', 'b', 'c']);
    expect(history.canUndo, isFalse);
  });

  test('random draw keeps the same team set', () {
    final teams = makeTeams(16);
    final drawn = TeamArranger.random(teams);
    expect(drawn.map((t) => t.teamId).toSet(), teams.map((t) => t.teamId).toSet());
    expect(drawn.length, 16);
  });
}
