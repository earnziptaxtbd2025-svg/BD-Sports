import 'package:bsp_qa/points_table.dart';
import 'package:test/test.dart';

void main() {
  group('Football table', () {
    final teams = ['A', 'B', 'C'];
    final results = [
      const FootballResult('A', 'B', 2, 1),
      const FootballResult('B', 'C', 0, 0),
      const FootballResult('C', 'A', 1, 3),
    ];
    test('computes standings correctly', () {
      final t = buildFootballTable(teams, results);
      expect(t.map((r) => r.team).toList(), ['A', 'B', 'C']);
      final a = t[0];
      expect([a.played, a.won, a.drawn, a.lost], [2, 2, 0, 0]);
      expect([a.goalsFor, a.goalsAgainst, a.goalDifference, a.points], [5, 2, 3, 6]);
      expect(a.winPercentage, 100);
      final b = t[1];
      expect([b.played, b.won, b.drawn, b.lost, b.points, b.goalDifference], [2, 0, 1, 1, 1, -1]);
      final c = t[2];
      expect([c.points, c.goalDifference], [1, -2]);
    });
    test('no results -> all zeros, no divide by zero', () {
      final t = buildFootballTable(teams, []);
      expect(t.every((r) => r.points == 0 && r.winPercentage == 0), isTrue);
    });
    test('result correction is reflected after recompute', () {
      final corrected = [
        const FootballResult('A', 'B', 1, 1),
        ...results.skip(1),
      ];
      final t = buildFootballTable(teams, corrected);
      expect(t.firstWhere((r) => r.team == 'B').points, 2);
    });
    test('invalid input rejected', () {
      expect(() => buildFootballTable(teams, [const FootballResult('A', 'A', 1, 0)]), throwsArgumentError);
      expect(() => buildFootballTable(teams, [const FootballResult('A', 'Z', 1, 0)]), throwsArgumentError);
      expect(() => buildFootballTable(teams, [const FootballResult('A', 'B', -1, 0)]), throwsArgumentError);
      expect(() => buildFootballTable(['A', 'A'], []), throwsArgumentError);
    });
    test('tie-break by goal difference then goals for', () {
      final t = buildFootballTable(['X', 'Y', 'Z', 'W'], [
        const FootballResult('X', 'Z', 1, 0),
        const FootballResult('Y', 'W', 4, 3),
      ]);
      // X and Y: 3 pts and GD +1 each; Y has more goals for
      expect(t.first.team, 'Y');
    });
  });

  group('Cricket table', () {
    test('overs notation', () {
      expect(oversToBalls('19.3'), 117);
      expect(oversToBalls('20'), 120);
      expect(oversToBalls('0.5'), 5);
      expect(() => oversToBalls('19.6'), throwsArgumentError);
      expect(() => oversToBalls('1.2.3'), throwsFormatException);
    });
    test('points and NRR for a single match', () {
      final t = buildCricketTable(['A', 'B'], [
        CricketMatch(
          teamA: 'A', teamB: 'B',
          runsA: 150, ballsFacedA: oversToBalls('20'),
          runsB: 140, ballsFacedB: oversToBalls('19.3'),
          outcome: CricketOutcome.teamAWon,
        ),
      ]);
      final a = t.first;
      expect(a.team, 'A');
      expect([a.played, a.won, a.lost, a.points], [1, 1, 0, 2]);
      expect(a.netRunRate, closeTo(0.3205, 0.0001));
      expect(t.last.netRunRate, closeTo(-0.3205, 0.0001));
      expect(t.last.points, 0);
    });
    test('no result counts as played, gives points, excluded from NRR', () {
      final base = CricketMatch(
        teamA: 'A', teamB: 'B', runsA: 150, ballsFacedA: 120,
        runsB: 140, ballsFacedB: 117, outcome: CricketOutcome.teamAWon);
      final withNr = CricketMatch(
        teamA: 'A', teamB: 'B', outcome: CricketOutcome.noResult);
      final t = buildCricketTable(['A', 'B'], [base, withNr]);
      final a = t.firstWhere((r) => r.team == 'A');
      expect([a.played, a.noResult, a.points], [2, 1, 3]);
      expect(a.netRunRate, closeTo(0.3205, 0.0001));
    });
    test('no NaN / Infinity when no balls faced', () {
      final t = buildCricketTable(['A', 'B'], []);
      for (final r in t) {
        expect(r.netRunRate.isNaN, isFalse);
        expect(r.netRunRate.isInfinite, isFalse);
      }
    });
    test('tie gives each team tie points', () {
      final t = buildCricketTable(['A', 'B'], [
        CricketMatch(teamA: 'A', teamB: 'B', runsA: 100, ballsFacedA: 120,
          runsB: 100, ballsFacedB: 120, outcome: CricketOutcome.tie),
      ]);
      expect(t.every((r) => r.tied == 1 && r.points == 1), isTrue);
    });
  });
}
