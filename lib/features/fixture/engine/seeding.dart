import '../domain/fixture_enums.dart';
import '../domain/fixture_models.dart';
import '../domain/team_source.dart';

/// Deterministic identifiers. A fixture id is a client-generated UUID; child
/// ids are derived from it, so regenerating the same plan gives the same ids
/// and a retried save can never create duplicates.
abstract final class FixtureIds {
  static String match(String fixtureId, int number) => '$fixtureId-m$number';
  static String round(String fixtureId, int number) => '$fixtureId-r$number';
  static String group(String fixtureId, int order) => '$fixtureId-g$order';
}

abstract final class Seeding {
  static bool isPowerOfTwo(int n) => n > 0 && (n & (n - 1)) == 0;

  /// Exact base-2 logarithm of a power of two.
  static int log2(int n) {
    var result = 0;
    var value = n;
    while (value > 1) {
      value >>= 1;
      result++;
    }
    return result;
  }

  /// Seed numbers (1-based) in bracket order, so that seed 1 and seed 2 can
  /// only meet in the final: n=8 -> [1, 8, 4, 5, 2, 7, 3, 6].
  static List<int> standardOrder(int n) {
    var order = <int>[1];
    while (order.length < n) {
      final size = order.length * 2;
      order = <int>[
        for (final seed in order) ...<int>[seed, size + 1 - seed],
      ];
    }
    return order;
  }

  /// Stable round key from the number of teams still in the round.
  static String roundKey(int teamsInRound) {
    switch (teamsInRound) {
      case 2:
        return 'final';
      case 4:
        return 'semi_final';
      case 8:
        return 'quarter_final';
      default:
        return 'round_of_$teamsInRound';
    }
  }

  /// Letter label for a 0-based group index: A..Z.
  static String groupName(int index) => String.fromCharCode(0x41 + index);
}

/// Mutable scratch structures used by the generators; frozen into immutable
/// [FixtureRound]s by [DraftFreezer].
class MatchDraft {
  MatchDraft(this.number, this.order, this.bracket);

  final int number;
  final int order;
  final BracketType bracket;
  TeamSource? a;
  TeamSource? b;
  int? winnerNext;
  int? loserNext;
  String? groupId;
}

class RoundDraft {
  RoundDraft(this.number, this.name, this.stage);

  final int number;
  final String name;
  final FixtureStage stage;
  final List<MatchDraft> matches = <MatchDraft>[];
  final List<String> byeTeamIds = <String>[];
}

abstract final class DraftFreezer {
  static List<FixtureRound> freeze(String fixtureId, List<RoundDraft> drafts) {
    String? idOf(int? number) =>
        number == null ? null : FixtureIds.match(fixtureId, number);
    String? teamOf(TeamSource source) =>
        source.isDirectTeam ? source.teamId : null;

    return <FixtureRound>[
      for (final round in drafts)
        FixtureRound(
          id: FixtureIds.round(fixtureId, round.number),
          fixtureId: fixtureId,
          name: round.name,
          roundNumber: round.number,
          stage: round.stage,
          byeTeamIds: List<String>.unmodifiable(round.byeTeamIds),
          matches: <FixtureMatch>[
            for (final m in round.matches)
              FixtureMatch(
                id: FixtureIds.match(fixtureId, m.number),
                fixtureId: fixtureId,
                roundId: FixtureIds.round(fixtureId, round.number),
                matchNumber: m.number,
                matchOrder: m.order,
                teamASource: m.a ?? (throw StateError('slot A not set')),
                teamBSource: m.b ?? (throw StateError('slot B not set')),
                teamAId: teamOf(m.a!),
                teamBId: teamOf(m.b!),
                winnerNextMatchId: idOf(m.winnerNext),
                loserNextMatchId: idOf(m.loserNext),
                groupId: m.groupId,
                bracketType: m.bracket,
              ),
          ],
        ),
    ];
  }
}
