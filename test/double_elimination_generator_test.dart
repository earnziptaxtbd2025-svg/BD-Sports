import 'package:bd_sports/features/fixture/fixture.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fixture_test_support.dart';

void main() {
  for (final n in <int>[8, 16, 32]) {
    final k = Seeding.log2(n);
    group('$n teams', () {
      final plan = generate(n, cfg(FixtureFormat.doubleElimination));
      final byId = {for (final m in plan.allMatches) m.id: m};

      test('match counts', () {
        expect(plan.fixture.totalMatches, 2 * n - 2);
        expect(plan.allMatches.where((m) => m.bracketType == BracketType.winners).length, n - 1);
        expect(plan.allMatches.where((m) => m.bracketType == BracketType.losers).length, n - 2);
        expect(plan.allMatches.where((m) => m.bracketType == BracketType.grandFinal).length, 1);
      });

      test('winners bracket is standard single elimination', () {
        final wb = plan.rounds.where((r) => r.stage == FixtureStage.winners).toList();
        expect(wb.length, k);
        expect(wb.map((r) => r.matches.length).toList(),
            <int>[for (var r = 1; r <= k; r++) n >> r]);
        expect(wb.first.matches.length * 2, n);
      });

      test('losers bracket has 2(k-1) rounds and receives every winners loser', () {
        final lb = plan.rounds.where((r) => r.stage == FixtureStage.losers).toList();
        expect(lb.length, 2 * (k - 1));
        expect(lb.last.name, 'lb_final');
        final wbMatches = plan.allMatches.where((m) => m.bracketType == BracketType.winners);
        for (final m in wbMatches) {
          final target = byId[m.loserNextMatchId]!;
          expect(target.bracketType, BracketType.losers);
          expect(<TeamSource>[target.teamASource, target.teamBSource],
              contains(TeamSource.loserOf(m.id)));
        }
      });

      test('losers bracket matches never receive a team directly', () {
        for (final m in plan.allMatches.where((m) => m.bracketType != BracketType.winners)) {
          expect(m.teamAId, isNull);
          expect(m.teamBId, isNull);
        }
      });

      test('grand final joins the winners and losers champions', () {
        final gf = plan.allMatches.singleWhere((m) => m.bracketType == BracketType.grandFinal);
        final wbFinal = plan.rounds.where((r) => r.stage == FixtureStage.winners).last.matches.single;
        final lbFinal = plan.rounds.where((r) => r.stage == FixtureStage.losers).last.matches.single;
        expect(gf.teamASource, TeamSource.winnerOf(wbFinal.id));
        expect(gf.teamBSource, TeamSource.winnerOf(lbFinal.id));
        expect(wbFinal.winnerNextMatchId, gf.id);
        expect(lbFinal.winnerNextMatchId, gf.id);
        expect(gf.winnerNextMatchId, isNull);
      });

      test('winner/loser source relationships are consistent both ways', () {
        for (final m in plan.allMatches) {
          for (final s in <TeamSource>[m.teamASource, m.teamBSource]) {
            if (s.type == SourceType.winnerOf) expect(byId[s.matchId]!.winnerNextMatchId, m.id);
            if (s.type == SourceType.loserOf) expect(byId[s.matchId]!.loserNextMatchId, m.id);
          }
          for (final next in <String?>[m.winnerNextMatchId, m.loserNextMatchId]) {
            if (next != null) {
              expect(byId.containsKey(next), isTrue);
              expect(byId[next]!.matchNumber, greaterThan(m.matchNumber));
            }
          }
        }
      });

      test('every team is eliminated after two losses (loser links exist)', () {
        // All matches except the grand final feed a winner slot; all winners
        // bracket matches also feed a loser slot.
        final noWinnerNext = plan.allMatches.where((m) => m.winnerNextMatchId == null).toList();
        expect(noWinnerNext.length, 1);
        expect(noWinnerNext.single.bracketType, BracketType.grandFinal);
        final withLoserNext = plan.allMatches.where((m) => m.loserNextMatchId != null).length;
        expect(withLoserNext, n - 1);
      });

      test('passes the validator and is deterministic', () {
        expect(FixtureValidator.validate(plan), isEmpty);
        expect(generate(n, cfg(FixtureFormat.doubleElimination)), plan);
      });
    });
  }

  test('reset final is only generated when explicitly enabled', () {
    final off = generate(8, cfg(FixtureFormat.doubleElimination));
    expect(off.allMatches.any((m) => m.bracketType == BracketType.resetFinal), isFalse);
    final on = generate(8, cfg(FixtureFormat.doubleElimination, reset: true));
    expect(on.fixture.totalMatches, 15);
    final gf = on.allMatches.singleWhere((m) => m.bracketType == BracketType.grandFinal);
    final reset = on.allMatches.singleWhere((m) => m.bracketType == BracketType.resetFinal);
    expect(gf.winnerNextMatchId, reset.id);
    expect(FixtureValidator.validate(on), isEmpty);
    expect(const FixtureConfiguration(format: FixtureFormat.doubleElimination).enableResetFinal, isFalse);
  });

  test('validator rejects a broken reference', () {
    final plan = generate(8, cfg(FixtureFormat.doubleElimination));
    final first = plan.rounds.first.matches.first;
    final broken = FixtureMatch(
      id: first.id, fixtureId: first.fixtureId, roundId: first.roundId,
      matchNumber: first.matchNumber, matchOrder: first.matchOrder,
      teamASource: first.teamASource, teamBSource: first.teamBSource,
      teamAId: first.teamAId, teamBId: first.teamBId,
      winnerNextMatchId: 'fx1-m9999', loserNextMatchId: first.loserNextMatchId,
      bracketType: first.bracketType,
    );
    final rounds = <FixtureRound>[
      FixtureRound(
        id: plan.rounds.first.id, fixtureId: 'fx1', name: plan.rounds.first.name,
        roundNumber: 1, stage: plan.rounds.first.stage,
        matches: <FixtureMatch>[broken, ...plan.rounds.first.matches.skip(1)],
      ),
      ...plan.rounds.skip(1),
    ];
    final bad = FixturePlan(fixture: plan.fixture, teams: plan.teams, groups: plan.groups, rounds: rounds);
    expect(FixtureValidator.validate(bad).map((i) => i.code),
        contains(FixtureIssueCode.invalidBracketLink));
  });
}
