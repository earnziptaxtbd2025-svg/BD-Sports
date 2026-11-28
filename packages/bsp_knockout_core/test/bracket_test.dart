import 'package:bsp_knockout_core/bsp_knockout_core.dart';
import 'package:test/test.dart';

void main() {
  test('byeOrder spreads byes across the bracket; bracketSize rounds up to a power of two', () {
    expect(byeOrder(8), [0, 4, 2, 6, 1, 5, 3, 7]);
    expect(byeOrder(1), [0]);
    expect([2, 3, 5, 9, 17, 32].map(bracketSize).toList(), [2, 4, 8, 16, 32, 32]);
  });

  test('skeleton: explicit progression map is correct for every supported size', () {
    final s = buildSkeleton(32);
    expect([1, 2, 3, 4, 5].map((r) => s.where((x) => x.roundNumber == r).length).toList(), [16, 8, 4, 2, 1]);
    SkeletonSlot m(int r, int p) => s.firstWhere((x) => x.roundNumber == r && x.bracketPosition == p);
    expect([m(1, 0).nextPosition, m(1, 0).nextSlot, m(1, 1).nextPosition, m(1, 1).nextSlot, m(1, 2).nextPosition, m(1, 2).nextSlot],
        [0, 'A', 0, 'B', 1, 'A']);
    expect(m(5, 0).roundType, 'FINAL');
    expect(m(5, 0).nextSlot, isNull);
    expect(() => buildSkeleton(12), throwsRangeError);
    for (final n in [4, 8, 16]) {
      expect(buildSkeleton(n).length, n - 1);
    }
  });

  test('skeleton with third place maps semi-final losers', () {
    final s = buildSkeleton(8, thirdPlace: true);
    final sf = s.where((x) => x.roundType == 'SEMI_FINAL').toList();
    expect(sf.map((x) => [x.loserNextRoundNumber, x.loserNextPosition, x.loserNextSlot]).toList(), [
      [3, 1, 'A'],
      [3, 1, 'B'],
    ]);
    expect(s.where((x) => x.roundType == 'THIRD_PLACE').length, 1);
    expect(() => buildSkeleton(2, thirdPlace: true), throwsRangeError);
  });

  test('ids: numeric ids stay numbers on the wire, others stay strings', () {
    expect(idOut('12'), 12);
    expect(idOut('0'), 0);
    expect(idOut('007'), '007');
    expect(idOut('a1b2'), 'a1b2');
    expect(idOut(null), isNull);
    expect(eq('1', 1), isTrue);
    expect(same(null, null), isTrue);
    expect(eq(null, null), isFalse);
  });

  test('DTO JSON round trip keeps every field', () {
    final dto = BracketDto(
      state: 'ready',
      tournament: const TournamentDto(
        id: '1',
        name: 'Cup',
        status: 'ongoing',
        progressionStatus: 'in_progress',
        currentRound: 1,
        currentRoundLabel: 'Final',
        totalTeams: 2,
        byes: 0,
        hasThirdPlace: false,
        championDeclared: false,
      ),
      stats: const StatsDto(totalMatches: 1, completed: 0, ongoing: 0, upcoming: 1),
      rounds: [
        RoundDto(roundNumber: 1, roundType: 'FINAL', label: 'Final', isFinal: true, totalMatches: 1, completedMatches: 0, byes: 0, matches: const [
          MatchDto(
            id: '7',
            matchNumber: 1,
            roundNumber: 1,
            roundType: 'FINAL',
            bracketPosition: 0,
            status: 'upcoming',
            isBye: false,
            teamA: TeamRef(id: '1', name: 'A'),
            teamB: TeamRef(id: '2', name: 'B'),
            waitingA: false,
            waitingB: false,
            advanced: false,
            needsAdvance: false,
          ),
        ]),
      ],
    );
    final back = BracketDto.fromJson(dto.toJson());
    expect(back.toJson(), dto.toJson());
    expect(back.rounds.single.matches.single.teamA!.name, 'A');
  });
}
