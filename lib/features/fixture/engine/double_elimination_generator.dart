import '../domain/fixture_enums.dart';
import '../domain/team_source.dart';
import 'knockout_generator.dart';
import 'seeding.dart';

/// Double-elimination structure for n = 2^k teams (k >= 2).
///
/// * Winners bracket: standard single elimination (n - 1 matches).
/// * Losers bracket: 2(k - 1) rounds, n - 2 matches. Odd rounds only pair
///   losers-bracket winners; even rounds bring in the losers of winners round
///   (j / 2 + 1). Round 1 pairs the losers of winners round 1.
/// * Grand final: winners champion vs losers champion.
/// * Optional reset final, only when `enableResetFinal` is configured.
///
/// Every link is stored as `winnerNext` / `loserNext` plus winner-of /
/// loser-of sources. No result-based progression happens here.
abstract final class DoubleEliminationGenerator {
  static List<RoundDraft> draft({
    required String fixtureId,
    required List<TeamSource> slots,
    bool resetFinal = false,
  }) {
    final n = slots.length;
    if (n < 4 || !Seeding.isPowerOfTwo(n)) {
      throw ArgumentError.value(n, 'slots', 'must be a power of two >= 4');
    }
    final k = Seeding.log2(n);
    String id(int number) => FixtureIds.match(fixtureId, number);

    final winners = KnockoutGenerator.draft(
      fixtureId: fixtureId,
      slots: slots,
      stage: FixtureStage.winners,
      bracket: BracketType.winners,
      namePrefix: 'wb_',
    );

    final losersRoundCount = 2 * (k - 1);
    int losersCount(int j) {
      if (j == 1) return n >> 2;
      return j.isEven ? n >> (j ~/ 2 + 1) : n >> ((j - 1) ~/ 2 + 2);
    }

    final losers = <RoundDraft>[];
    var number = n; // winners bracket used 1 .. n - 1
    for (var j = 1; j <= losersRoundCount; j++) {
      final round = RoundDraft(
        k + j,
        j == losersRoundCount ? 'lb_final' : 'lb_r$j',
        FixtureStage.losers,
      );
      for (var i = 0; i < losersCount(j); i++) {
        round.matches.add(MatchDraft(number++, i, BracketType.losers));
      }
      losers.add(round);
    }

    // Wire the losers bracket.
    for (var j = 1; j <= losersRoundCount; j++) {
      final matches = losers[j - 1].matches;
      if (j == 1) {
        final drops = winners[0].matches;
        for (var i = 0; i < matches.length; i++) {
          matches[i].a = TeamSource.loserOf(id(drops[2 * i].number));
          matches[i].b = TeamSource.loserOf(id(drops[2 * i + 1].number));
          drops[2 * i].loserNext = matches[i].number;
          drops[2 * i + 1].loserNext = matches[i].number;
        }
      } else if (j.isEven) {
        final t = j ~/ 2;
        final previous = losers[j - 2].matches;
        final drops = winners[t].matches; // winners round t + 1
        for (var i = 0; i < matches.length; i++) {
          // Alternate the drop order so players do not meet again at once.
          final drop = drops[t.isOdd ? drops.length - 1 - i : i];
          matches[i].a = TeamSource.winnerOf(id(previous[i].number));
          matches[i].b = TeamSource.loserOf(id(drop.number));
          previous[i].winnerNext = matches[i].number;
          drop.loserNext = matches[i].number;
        }
      } else {
        final previous = losers[j - 2].matches;
        for (var i = 0; i < matches.length; i++) {
          matches[i].a = TeamSource.winnerOf(id(previous[2 * i].number));
          matches[i].b = TeamSource.winnerOf(id(previous[2 * i + 1].number));
          previous[2 * i].winnerNext = matches[i].number;
          previous[2 * i + 1].winnerNext = matches[i].number;
        }
      }
    }

    final winnersFinal = winners.last.matches.single;
    final losersFinal = losers.last.matches.single;
    final grandRound = RoundDraft(
      k + losersRoundCount + 1,
      'grand_final',
      FixtureStage.grandFinal,
    );
    final grand = MatchDraft(number++, 0, BracketType.grandFinal)
      ..a = TeamSource.winnerOf(id(winnersFinal.number))
      ..b = TeamSource.winnerOf(id(losersFinal.number));
    winnersFinal.winnerNext = grand.number;
    losersFinal.winnerNext = grand.number;
    grandRound.matches.add(grand);

    final rounds = <RoundDraft>[...winners, ...losers, grandRound];
    if (resetFinal) {
      final resetRound = RoundDraft(
        grandRound.number + 1,
        'reset_final',
        FixtureStage.grandFinal,
      );
      final reset = MatchDraft(number++, 0, BracketType.resetFinal)
        ..a = TeamSource.winnerOf(id(grand.number))
        ..b = TeamSource.loserOf(id(grand.number));
      grand.winnerNext = reset.number;
      grand.loserNext = reset.number;
      resetRound.matches.add(reset);
      rounds.add(resetRound);
    }
    return rounds;
  }
}
