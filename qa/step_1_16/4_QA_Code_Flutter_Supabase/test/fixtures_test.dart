import 'package:bsp_qa/fixtures.dart';
import 'package:test/test.dart';

List<String> teams(int n) => [for (var i = 1; i <= n; i++) 'T$i'];

void main() {
  group('Knockout generation', () {
    for (final n in [8, 16, 32]) {
      test('$n teams -> ${n - 1} matches, every team once in round 1', () {
        final b = KnockoutBracket.generate(teams(n));
        expect(b.totalMatches, n - 1);
        final seen = <String>[];
        for (final m in b.rounds[0]) {
          seen.add(m.teamA!);
          seen.add(m.teamB!);
        }
        expect(seen.toSet().length, n);
        expect(b.champion, isNull);
      });
    }
    test('round names for 32 teams', () {
      final b = KnockoutBracket.generate(teams(32));
      expect([for (var r = 0; r < b.rounds.length; r++) b.roundName(r)],
          ['Round of 32', 'Round of 16', 'Quarter-Final', 'Semi-Final', 'Final']);
    });
    test('6 teams -> 2 byes auto-advanced', () {
      final b = KnockoutBracket.generate(teams(6));
      expect(b.rounds[0].where((m) => m.isBye).length, 2);
      expect(b.rounds[1].every((m) => m.teamA != null || m.teamB != null), isTrue);
    });
    test('invalid team lists rejected', () {
      expect(() => KnockoutBracket.generate(['A']), throwsArgumentError);
      expect(() => KnockoutBracket.generate(['A', 'A']), throwsArgumentError);
    });
  });

  group('Knockout progression', () {
    test('full 8-team run declares champion only after final', () {
      final b = KnockoutBracket.generate(teams(8));
      for (var r = 0; r < b.rounds.length; r++) {
        for (var i = 0; i < b.rounds[r].length; i++) {
          expect(b.champion, isNull);
          final m = b.rounds[r][i];
          b.submitResult(r, i, m.teamA!);
        }
      }
      expect(b.champion, isNotNull);
      expect(b.champion, b.rounds.last.single.teamA);
    });
    test('winner is placed in correct next slot', () {
      final b = KnockoutBracket.generate(teams(8));
      b.submitResult(0, 0, b.rounds[0][0].teamB!);
      expect(b.rounds[1][0].teamA, b.rounds[0][0].teamB);
      b.submitResult(0, 1, b.rounds[0][1].teamA!);
      expect(b.rounds[1][0].teamB, b.rounds[0][1].teamA);
    });
    test('duplicate submission is idempotent', () {
      final b = KnockoutBracket.generate(teams(8));
      final w = b.rounds[0][0].teamA!;
      b.submitResult(0, 0, w);
      b.submitResult(0, 0, w);
      expect(b.rounds[1][0].teamA, w);
    });
    test('winner must be a participant', () {
      final b = KnockoutBracket.generate(teams(8));
      expect(() => b.submitResult(0, 0, 'Nobody'), throwsArgumentError);
    });
    test('cannot submit before participants are known', () {
      final b = KnockoutBracket.generate(teams(8));
      expect(() => b.submitResult(1, 0, 'T1'), throwsStateError);
    });
    test('correction allowed before next match result, blocked after', () {
      final b = KnockoutBracket.generate(teams(8));
      final m0 = b.rounds[0][0];
      final first = m0.teamA!;
      final second = m0.teamB!;
      b.submitResult(0, 0, first);
      b.submitResult(0, 0, second); // correction
      expect(b.rounds[1][0].teamA, second);
      b.submitResult(0, 1, b.rounds[0][1].teamA!);
      b.submitResult(1, 0, b.rounds[1][0].teamA!);
      expect(() => b.submitResult(0, 0, first), throwsStateError);
    });
  });

  group('League fixtures', () {
    for (final n in [4, 5, 8, 16]) {
      test('$n teams -> n(n-1)/2 unique pairings', () {
        final rounds = roundRobin(teams(n));
        final pairs = <String>{};
        var count = 0;
        for (final r in rounds) {
          final inRound = <String>{};
          for (final p in r) {
            final key = ([p.home, p.away]..sort()).join('|');
            expect(pairs.add(key), isTrue, reason: 'duplicate $key');
            expect(inRound.add(p.home), isTrue, reason: 'team twice in one round');
            expect(inRound.add(p.away), isTrue, reason: 'team twice in one round');
            count++;
          }
        }
        expect(count, n * (n - 1) ~/ 2);
      });
    }
  });
}
