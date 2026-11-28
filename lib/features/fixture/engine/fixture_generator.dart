import '../domain/fixture.dart';
import '../domain/fixture_configuration.dart';
import '../domain/fixture_enums.dart';
import '../domain/fixture_models.dart';
import '../domain/team_source.dart';
import 'double_elimination_generator.dart';
import 'fixture_rules.dart';
import 'fixture_validator.dart';
import 'group_knockout_generator.dart';
import 'group_stage_generator.dart';
import 'knockout_generator.dart';
import 'league_generator.dart';
import 'seeding.dart';

class FixtureGenerationException implements Exception {
  const FixtureGenerationException(this.issues);

  final List<FixtureIssue> issues;

  @override
  String toString() => 'FixtureGenerationException($issues)';
}

/// Everything the generator needs. [teams] must already be the SELECTED,
/// APPROVED teams in their final arrangement order (see `TeamArranger`).
class GenerationInput {
  const GenerationInput({
    required this.fixtureId,
    required this.tournamentId,
    required this.createdBy,
    required this.teams,
    required this.configuration,
    required this.now,
    this.groups,
    this.version = 1,
  });

  /// Client-generated UUID. Child ids are derived from it.
  final String fixtureId;
  final String tournamentId;
  final String createdBy;
  final List<FixtureTeam> teams;
  final FixtureConfiguration configuration;

  /// Injected clock so the same input always yields the same plan.
  final DateTime now;

  /// Optional manual group assignment (team ids per group, in group order).
  /// When null the groups are created with the snake distribution.
  final List<List<String>>? groups;
  final int version;
}

/// Pure entry point: validated input in, complete validated plan out.
/// The returned plan is a `draft`; confirming it is a separate explicit step.
abstract final class FixtureGenerator {
  static FixturePlan generate(GenerationInput input) {
    final config = input.configuration;
    final teamIds = input.teams.map((t) => t.teamId).toList(growable: false);
    final unique = teamIds.toSet();
    final issues = <FixtureIssue>[
      if (unique.length != teamIds.length)
        const FixtureIssue(FixtureIssueCode.duplicateTeam),
      ...FixtureRules.checkConfiguration(config, unique.length),
    ];
    final manualGroups = input.groups;
    if (issues.isEmpty && config.format.hasGroups && manualGroups != null) {
      issues.addAll(FixtureRules.checkGroupAssignment(manualGroups, unique, config));
    }
    if (issues.isNotEmpty) throw FixtureGenerationException(issues);

    final fixtureId = input.fixtureId;
    List<List<String>> groupLists = const <List<String>>[];
    final List<RoundDraft> drafts;
    switch (config.format) {
      case FixtureFormat.knockout:
        drafts = KnockoutGenerator.draft(
          fixtureId: fixtureId,
          slots: <TeamSource>[for (final id in teamIds) TeamSource.team(id)],
        );
      case FixtureFormat.doubleElimination:
        drafts = DoubleEliminationGenerator.draft(
          fixtureId: fixtureId,
          slots: <TeamSource>[for (final id in teamIds) TeamSource.team(id)],
          resetFinal: config.enableResetFinal,
        );
      case FixtureFormat.league:
        drafts = LeagueGenerator.draft(
          fixtureId: fixtureId,
          teamIds: teamIds,
          roundRobin: config.roundRobin,
        );
      case FixtureFormat.groupStage:
        groupLists = manualGroups ??
            GroupDistribution.distribute(teamIds, config.groupCount!);
        drafts = GroupStageGenerator.draft(
          fixtureId: fixtureId,
          groups: groupLists,
          roundRobin: config.roundRobin,
        );
      case FixtureFormat.groupKnockout:
        groupLists = manualGroups ??
            GroupDistribution.distribute(teamIds, config.groupCount!);
        drafts = GroupKnockoutGenerator.draft(
          fixtureId: fixtureId,
          groups: groupLists,
          roundRobin: config.roundRobin,
          qualifiersPerGroup: config.qualifiersPerGroup!,
        );
    }

    final rounds = DraftFreezer.freeze(fixtureId, drafts);
    final groups = <FixtureGroup>[
      for (var g = 0; g < groupLists.length; g++)
        FixtureGroup(
          id: FixtureIds.group(fixtureId, g + 1),
          name: Seeding.groupName(g),
          teamIds: List<String>.unmodifiable(groupLists[g]),
          groupOrder: g + 1,
        ),
    ];
    final plan = FixturePlan(
      fixture: Fixture(
        id: fixtureId,
        tournamentId: input.tournamentId,
        format: config.format,
        status: FixtureStatus.draft,
        totalTeams: teamIds.length,
        totalMatches: rounds.fold<int>(0, (sum, r) => sum + r.matches.length),
        totalRounds: rounds.length,
        version: input.version,
        configuration: config,
        createdBy: input.createdBy,
        createdAt: input.now.toUtc(),
        updatedAt: input.now.toUtc(),
      ),
      teams: _placedTeams(input.teams, groups),
      groups: groups,
      rounds: rounds,
    );

    final problems = FixtureValidator.validate(plan);
    if (problems.isNotEmpty) throw FixtureGenerationException(problems);
    return plan;
  }

  /// Keeps the registration seed, records the arrangement position (index in
  /// the order for brackets / leagues, index inside the group for groups).
  static List<FixtureTeam> _placedTeams(
    List<FixtureTeam> ordered,
    List<FixtureGroup> groups,
  ) {
    if (groups.isEmpty) {
      return <FixtureTeam>[
        for (var i = 0; i < ordered.length; i++) ordered[i].copyWith(position: i),
      ];
    }
    final byId = <String, FixtureTeam>{for (final t in ordered) t.teamId: t};
    return <FixtureTeam>[
      for (final group in groups)
        for (var i = 0; i < group.teamIds.length; i++)
          byId[group.teamIds[i]]!.copyWith(groupId: group.id, position: i),
    ];
  }
}
