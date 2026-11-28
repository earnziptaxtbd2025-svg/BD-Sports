import 'package:bd_sports/features/fixture/fixture.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fixture_test_support.dart';

void main() {
  List<FixtureIssueCode> codes(List<FixtureIssue> i) => i.map((e) => e.code).toList();

  group('approved teams', () {
    test('only approved registrations are accepted', () {
      final issues = FixtureRules.checkSelection(<RegisteredTeam>[
        for (var i = 1; i <= 7; i++) RegisteredTeam(teamId: 't$i', status: 'approved'),
        const RegisteredTeam(teamId: 'p', status: 'pending'),
        const RegisteredTeam(teamId: 'r', status: 'rejected'),
        const RegisteredTeam(teamId: 'w', status: 'waiting_list'),
        const RegisteredTeam(teamId: 'x', status: 'withdrawn'),
      ], FixtureFormat.knockout);
      expect(codes(issues).where((c) => c == FixtureIssueCode.teamNotApproved).length, 4);
    });

    test('duplicate team is reported', () {
      final issues = FixtureRules.checkSelection(<RegisteredTeam>[
        for (var i = 1; i <= 8; i++) RegisteredTeam(teamId: 't$i', status: 'approved'),
        const RegisteredTeam(teamId: 't1', status: 'approved'),
      ], FixtureFormat.league);
      expect(codes(issues), contains(FixtureIssueCode.duplicateTeam));
    });

    test('not enough approved teams', () {
      final issues = FixtureRules.checkSelection(<RegisteredTeam>[
        const RegisteredTeam(teamId: 'a', status: 'approved'),
      ], FixtureFormat.knockout);
      expect(codes(issues), contains(FixtureIssueCode.notEnoughApprovedTeams));
    });
  });

  group('team count', () {
    test('knockout / double elimination only support 8, 16, 32', () {
      for (final format in <FixtureFormat>[FixtureFormat.knockout, FixtureFormat.doubleElimination]) {
        for (final n in <int>[8, 16, 32]) {
          expect(FixtureRules.checkConfiguration(cfg(format), n), isEmpty);
        }
        for (final n in <int>[9, 12, 24, 33, 64]) {
          expect(codes(FixtureRules.checkConfiguration(cfg(format), n)),
              <FixtureIssueCode>[FixtureIssueCode.invalidTeamCount]);
        }
      }
    });

    test('league accepts any count from 3', () {
      expect(FixtureRules.checkConfiguration(cfg(FixtureFormat.league), 7), isEmpty);
      expect(FixtureRules.checkConfiguration(cfg(FixtureFormat.league), 2), isNotEmpty);
    });
  });

  group('groups and qualification', () {
    test('group count must leave at least two teams per group', () {
      expect(FixtureRules.checkConfiguration(cfg(FixtureFormat.groupStage, groups: 4), 16), isEmpty);
      expect(codes(FixtureRules.checkConfiguration(cfg(FixtureFormat.groupStage, groups: 5), 8)),
          contains(FixtureIssueCode.invalidGroupConfig));
      expect(FixtureRules.checkConfiguration(cfg(FixtureFormat.groupStage), 8), isNotEmpty);
      expect(FixtureRules.checkConfiguration(cfg(FixtureFormat.groupStage, groups: 1), 8), isNotEmpty);
    });

    test('qualifiers must fit a bracket exactly', () {
      expect(FixtureRules.checkConfiguration(cfg(FixtureFormat.groupKnockout, groups: 4, qualifiers: 2), 16), isEmpty);
      expect(codes(FixtureRules.checkConfiguration(cfg(FixtureFormat.groupKnockout, groups: 4, qualifiers: 3), 20)),
          contains(FixtureIssueCode.invalidKnockoutSlots));
      expect(codes(FixtureRules.checkConfiguration(cfg(FixtureFormat.groupKnockout, groups: 4, qualifiers: 4), 16)),
          contains(FixtureIssueCode.invalidQualification));
      expect(codes(FixtureRules.checkConfiguration(cfg(FixtureFormat.groupKnockout, groups: 4), 16)),
          contains(FixtureIssueCode.invalidQualification));
    });

    test('manual group assignment: empty, duplicate and missing teams', () {
      final all = <String>{for (var i = 1; i <= 8; i++) 't$i'};
      final config = cfg(FixtureFormat.groupStage, groups: 2);
      expect(FixtureRules.checkGroupAssignment(<List<String>>[
        <String>['t1', 't2', 't3', 't4'],
        <String>['t5', 't6', 't7', 't8'],
      ], all, config), isEmpty);
      final bad = FixtureRules.checkGroupAssignment(<List<String>>[
        <String>['t1', 't2', 't3', 't4', 't5'],
        <String>['t5', 't6'],
      ], all, config);
      expect(codes(bad), containsAll(<FixtureIssueCode>[
        FixtureIssueCode.teamInMultipleGroups,
        FixtureIssueCode.missingTeam,
      ]));
      expect(codes(FixtureRules.checkGroupAssignment(<List<String>>[
        all.toList(),
        <String>[],
      ], all, config)), contains(FixtureIssueCode.emptyGroup));
    });
  });

  group('manual arrangement', () {
    test('rejects duplicates, unknown and missing teams', () {
      final selected = <String>{'a', 'b', 'c'};
      expect(FixtureRules.checkArrangement(<String>['a', 'b', 'c'], selected), isEmpty);
      final bad = FixtureRules.checkArrangement(<String>['a', 'a', 'z'], selected);
      expect(codes(bad), containsAll(<FixtureIssueCode>[
        FixtureIssueCode.duplicateTeam,
        FixtureIssueCode.unknownTeam,
        FixtureIssueCode.missingTeam,
      ]));
    });
  });

  group('permission and confirmation', () {
    test('unknown tournament and non-organizer', () {
      expect(codes(FixtureRules.checkAccess(tournamentExists: false, canManage: true)),
          <FixtureIssueCode>[FixtureIssueCode.tournamentNotFound]);
      expect(codes(FixtureRules.checkAccess(tournamentExists: true, canManage: false)),
          <FixtureIssueCode>[FixtureIssueCode.unauthorized]);
      expect(FixtureRules.checkAccess(tournamentExists: true, canManage: true), isEmpty);
    });

    test('saving needs confirmation; replacing needs a second confirmation', () {
      expect(codes(FixtureRules.checkSave(organizerConfirmed: false, hasConfirmedFixture: false, replaceConfirmed: false)),
          <FixtureIssueCode>[FixtureIssueCode.notConfirmed]);
      expect(codes(FixtureRules.checkSave(organizerConfirmed: true, hasConfirmedFixture: true, replaceConfirmed: false)),
          <FixtureIssueCode>[FixtureIssueCode.existingFixtureNeedsConfirmation]);
      expect(FixtureRules.checkSave(organizerConfirmed: true, hasConfirmedFixture: true, replaceConfirmed: true), isEmpty);
      expect(FixtureRules.checkSave(organizerConfirmed: true, hasConfirmedFixture: false, replaceConfirmed: false), isEmpty);
    });
  });

  test('generator refuses invalid configuration instead of producing a fixture', () {
    expect(() => generate(12, cfg(FixtureFormat.knockout)),
        throwsA(isA<FixtureGenerationException>()));
  });
}
