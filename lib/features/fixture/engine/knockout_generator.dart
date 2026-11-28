import '../domain/fixture_enums.dart';
import '../domain/team_source.dart';
import 'seeding.dart';

/// Single-elimination bracket builder.
///
/// Slots are consumed pairwise as first-round matches (slot 0 vs 1, 2 vs 3
/// ...), so the arrangement order IS the bracket order. No results are
/// produced and no winner is ever advanced here: later rounds only record
/// "winner of match X" relationships for Step 1.9 / 1.12.
abstract final class KnockoutGenerator {
  /// [slots] length must be a power of two, at least 2.
  static List<RoundDraft> draft({
    required String fixtureId,
    required List<TeamSource> slots,
    int startRound = 1,
    int startMatch = 1,
    FixtureStage stage = FixtureStage.knockout,
    BracketType bracket = BracketType.knockout,
    String namePrefix = '',
  }) {
    final n = slots.length;
    if (n < 2 || !Seeding.isPowerOfTwo(n)) {
      throw ArgumentError.value(n, 'slots', 'must be a power of two >= 2');
    }
    final roundCount = Seeding.log2(n);
    final firstNumbers = <int>[];
    var next = startMatch;
    for (var r = 0; r < roundCount; r++) {
      firstNumbers.add(next);
      next += n >> (r + 1);
    }

    final rounds = <RoundDraft>[];
    for (var r = 0; r < roundCount; r++) {
      final round = RoundDraft(
        startRound + r,
        '$namePrefix${Seeding.roundKey(n >> r)}',
        stage,
      );
      final count = n >> (r + 1);
      for (var i = 0; i < count; i++) {
        final match = MatchDraft(firstNumbers[r] + i, i, bracket);
        if (r == 0) {
          match.a = slots[2 * i];
          match.b = slots[2 * i + 1];
        } else {
          final previous = rounds[r - 1].matches;
          final left = previous[2 * i];
          final right = previous[2 * i + 1];
          match.a = TeamSource.winnerOf(FixtureIds.match(fixtureId, left.number));
          match.b = TeamSource.winnerOf(FixtureIds.match(fixtureId, right.number));
          left.winnerNext = match.number;
          right.winnerNext = match.number;
        }
        round.matches.add(match);
      }
      rounds.add(round);
    }
    return rounds;
  }
}
