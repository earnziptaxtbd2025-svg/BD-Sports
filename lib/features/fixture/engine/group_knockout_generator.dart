import '../domain/fixture_enums.dart';
import '../domain/team_source.dart';
import 'group_stage_generator.dart';
import 'knockout_generator.dart';
import 'seeding.dart';

/// Group stage followed by a knockout bracket made of qualification
/// placeholders ("Group A - 1st place").
///
/// Nobody qualifies automatically: standings and results belong to later
/// steps, so the knockout slots only reference `groupPosition` sources.
abstract final class GroupKnockoutGenerator {
  static List<RoundDraft> draft({
    required String fixtureId,
    required List<List<String>> groups,
    required RoundRobinType roundRobin,
    required int qualifiersPerGroup,
  }) {
    final groupRounds = GroupStageGenerator.draft(
      fixtureId: fixtureId,
      groups: groups,
      roundRobin: roundRobin,
    );
    var lastMatch = 0;
    for (final round in groupRounds) {
      for (final match in round.matches) {
        if (match.number > lastMatch) lastMatch = match.number;
      }
    }

    final slots = knockoutSlots(
      fixtureId: fixtureId,
      groupCount: groups.length,
      qualifiersPerGroup: qualifiersPerGroup,
    );
    final knockoutRounds = KnockoutGenerator.draft(
      fixtureId: fixtureId,
      slots: slots,
      startRound: groupRounds.length + 1,
      startMatch: lastMatch + 1,
    );
    return <RoundDraft>[...groupRounds, ...knockoutRounds];
  }

  /// Bracket slots in bracket order. Qualifiers are ranked "all group winners
  /// first, then all runners-up, ..." and placed with standard seeding, so two
  /// teams of the same group cannot meet in the first knockout round.
  static List<TeamSource> knockoutSlots({
    required String fixtureId,
    required int groupCount,
    required int qualifiersPerGroup,
  }) {
    final ranked = <TeamSource>[
      for (var place = 1; place <= qualifiersPerGroup; place++)
        for (var g = 1; g <= groupCount; g++)
          TeamSource.groupPosition(FixtureIds.group(fixtureId, g), place),
    ];
    final order = Seeding.standardOrder(ranked.length);
    return <TeamSource>[for (final seed in order) ranked[seed - 1]];
  }
}
