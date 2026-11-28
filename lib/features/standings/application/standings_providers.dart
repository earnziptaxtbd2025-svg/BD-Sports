import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../fixture/application/fixture_providers.dart';
import '../../fixture/domain/fixture_enums.dart';
import '../../fixture/domain/fixture_models.dart';
import '../../fixture/domain/fixture.dart';
import '../../matches/data/match_repository.dart';
import '../../matches/domain/match_models.dart';
import '../../matches/presentation/providers/match_providers.dart';
import '../domain/standings_models.dart';
import '../engine/football_standings_engine.dart';

/// Whether a points table can be shown for a tournament, and why not.
enum StandingsAvailability {
  ready,
  tournamentNotFound,

  /// Cricket has its own table (net run rate).
  notFootball,

  /// Knockout and double elimination have brackets, not a points table.
  formatWithoutTable,
}

class StandingsOutcome {
  const StandingsOutcome._(
    this.availability, {
    this.result,
    this.format,
    this.fromCache = false,
  });

  const StandingsOutcome.ready({
    required StandingsResult result,
    required StandingsFormat format,
    bool fromCache = false,
  }) : this._(
          StandingsAvailability.ready,
          result: result,
          format: format,
          fromCache: fromCache,
        );

  const StandingsOutcome.unavailable(StandingsAvailability availability)
      : this._(availability);

  final StandingsAvailability availability;
  final StandingsResult? result;
  final StandingsFormat? format;

  /// True when the matches come from the copy saved on the phone (no internet).
  final bool fromCache;
}

/// Turns the saved matches, approved teams and confirmed fixture into engine input.
/// A pure function, so it is easy to test.
abstract final class StandingsInputBuilder {
  static StandingsOutcome build({
    required MatchListData list,
    required List<TeamLite> approvedTeams,
    FixturePlan? plan,
  }) {
    final TournamentLite? tournament = list.tournament;
    if (tournament == null) {
      return const StandingsOutcome.unavailable(
        StandingsAvailability.tournamentNotFound,
      );
    }
    if (tournament.sport != MatchSport.football) {
      return const StandingsOutcome.unavailable(
        StandingsAvailability.notFootball,
      );
    }

    final StandingsFormat? format = formatOf(plan);
    if (format == null) {
      return const StandingsOutcome.unavailable(
        StandingsAvailability.formatWithoutTable,
      );
    }

    final List<StandingsGroup> groups = <StandingsGroup>[
      if (format.isGrouped && plan != null)
        for (final FixtureGroup g in plan.groups)
          StandingsGroup(id: g.id, name: g.name),
    ];
    final Map<String, String> groupOfTeam = <String, String>{
      if (format.isGrouped && plan != null)
        for (final FixtureGroup g in plan.groups)
          for (final String teamId in g.teamIds) teamId: g.id,
    };
    final Map<String, String> groupIdByName = <String, String>{
      for (final StandingsGroup g in groups) _key(g.name): g.id,
    };

    final List<StandingsTeam> teams = <StandingsTeam>[
      for (final TeamLite team in approvedTeams)
        StandingsTeam(
          teamId: team.id,
          name: team.name,
          logoUrl: team.logoUrl,
          groupId: groupOfTeam[team.id],
        ),
    ];

    final List<StandingsMatch> matches = <StandingsMatch>[
      for (final MatchEntity m in list.matches)
        StandingsMatch(
          id: m.id,
          homeTeamId: m.homeTeamId,
          awayTeamId: m.awayTeamId,
          homeGoals: m.result?.homeScore,
          awayGoals: m.result?.awayScore,
          groupId: m.groupName == null ? null : groupIdByName[_key(m.groupName!)],
          isFootball: true,
          isCompleted: m.status == MatchStatus.completed,
          hasFinalResult: m.result != null,
        ),
    ];

    return StandingsOutcome.ready(
      result: FootballStandingsEngine.calculate(
        format: format,
        groups: groups,
        teams: teams,
        matches: matches,
      ),
      format: format,
      fromCache: list.fromCache,
    );
  }

  /// No confirmed fixture yet: one common table. Knockout formats have no table.
  static StandingsFormat? formatOf(FixturePlan? plan) {
    if (plan == null) return StandingsFormat.league;
    switch (plan.fixture.format) {
      case FixtureFormat.league:
        return StandingsFormat.league;
      case FixtureFormat.groupStage:
        return StandingsFormat.group;
      case FixtureFormat.groupKnockout:
        return StandingsFormat.groupKnockout;
      case FixtureFormat.knockout:
      case FixtureFormat.doubleElimination:
        return null;
    }
  }

  /// "Group A", "group  a" and "A" all name the same group.
  static String _key(String text) => text
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceFirst(RegExp(r'^(group|গ্রুপ) '), '');
}

/// The points table of one tournament. It is calculated on the phone from the saved
/// matches, so it works offline and is always right after a result is saved or changed.
final standingsProvider =
    FutureProvider.autoDispose.family<StandingsOutcome, String>((
  ref,
  tournamentId,
) async {
  final MatchListData list =
      await ref.watch(matchesForTournamentProvider(tournamentId).future);
  final List<TeamLite> teams =
      await ref.watch(approvedTeamsProvider(tournamentId).future);
  FixturePlan? plan;
  try {
    plan = await ref.watch(fixtureRepositoryProvider).currentFixture(tournamentId);
  } on Object {
    plan = null; // no fixture available: show one common table
  }
  return StandingsInputBuilder.build(
    list: list,
    approvedTeams: teams,
    plan: plan,
  );
});
