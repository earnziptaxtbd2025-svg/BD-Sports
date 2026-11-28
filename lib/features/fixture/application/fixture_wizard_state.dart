import 'dart:math';

import '../data/fixture_data_models.dart';
import '../domain/fixture.dart';
import '../domain/fixture_configuration.dart';
import '../domain/fixture_enums.dart';
import '../domain/fixture_models.dart';
import '../engine/fixture_rules.dart';
import '../engine/team_arranger.dart';

enum FixtureLoadError { notFound, unauthorized, failed }

/// The arrangement being edited: team order, and (group formats) the groups.
/// [groups] stays null while the groups are derived automatically.
class ArrangementValue {
  const ArrangementValue(this.order, this.groups);

  final List<FixtureTeam> order;
  final List<List<String>>? groups;
}

const Object _keep = Object();

class FixtureWizardState {
  const FixtureWizardState({
    required this.tournamentId,
    this.loading = true,
    this.busy = false,
    this.loadError,
    this.tournament,
    this.eligible = const <ApprovedTeam>[],
    this.selectedIds = const <String>[],
    this.format,
    this.config,
    this.arrangement = ArrangementMethod.automatic,
    this.history,
    this.plan,
    this.issues = const <FixtureIssue>[],
    this.existing,
    this.sync = FixtureSyncInfo.idle,
    this.fixtureId,
    this.draftSaved = false,
    this.justConfirmed = false,
  });

  final String tournamentId;
  final bool loading;

  /// True while confirming; blocks double taps / duplicate confirmation.
  final bool busy;
  final FixtureLoadError? loadError;
  final ManagedTournament? tournament;
  final List<ApprovedTeam> eligible;

  /// Selected team ids in selection order (no duplicates).
  final List<String> selectedIds;
  final FixtureFormat? format;
  final FixtureConfiguration? config;
  final ArrangementMethod arrangement;
  final ArrangementHistory<ArrangementValue>? history;
  final FixturePlan? plan;
  final List<FixtureIssue> issues;

  /// The active confirmed fixture, if any.
  final FixturePlan? existing;
  final FixtureSyncInfo sync;
  final String? fixtureId;
  final bool draftSaved;
  final bool justConfirmed;

  ArrangementValue? get arrangementValue => history?.current;

  List<ApprovedTeam> get selectedTeams {
    final byId = <String, ApprovedTeam>{for (final t in eligible) t.teamId: t};
    return <ApprovedTeam>[
      for (final id in selectedIds)
        if (byId[id] != null) byId[id]!,
    ];
  }

  int get selectedCount => selectedIds.length;

  bool get hasExisting => existing != null;

  FixtureWizardState copyWith({
    bool? loading,
    bool? busy,
    Object? loadError = _keep,
    Object? tournament = _keep,
    List<ApprovedTeam>? eligible,
    List<String>? selectedIds,
    Object? format = _keep,
    Object? config = _keep,
    ArrangementMethod? arrangement,
    Object? history = _keep,
    Object? plan = _keep,
    List<FixtureIssue>? issues,
    Object? existing = _keep,
    FixtureSyncInfo? sync,
    Object? fixtureId = _keep,
    bool? draftSaved,
    bool? justConfirmed,
  }) {
    return FixtureWizardState(
      tournamentId: tournamentId,
      loading: loading ?? this.loading,
      busy: busy ?? this.busy,
      loadError: identical(loadError, _keep) ? this.loadError : loadError as FixtureLoadError?,
      tournament: identical(tournament, _keep) ? this.tournament : tournament as ManagedTournament?,
      eligible: eligible ?? this.eligible,
      selectedIds: selectedIds ?? this.selectedIds,
      format: identical(format, _keep) ? this.format : format as FixtureFormat?,
      config: identical(config, _keep) ? this.config : config as FixtureConfiguration?,
      arrangement: arrangement ?? this.arrangement,
      history: identical(history, _keep)
          ? this.history
          : history as ArrangementHistory<ArrangementValue>?,
      plan: identical(plan, _keep) ? this.plan : plan as FixturePlan?,
      issues: issues ?? this.issues,
      existing: identical(existing, _keep) ? this.existing : existing as FixturePlan?,
      sync: sync ?? this.sync,
      fixtureId: identical(fixtureId, _keep) ? this.fixtureId : fixtureId as String?,
      draftSaved: draftSaved ?? this.draftSaved,
      justConfirmed: justConfirmed ?? this.justConfirmed,
    );
  }
}

/// Sensible starting configuration per format and team count.
abstract final class FixtureDefaults {
  static FixtureConfiguration config(FixtureFormat format, int teamCount) {
    switch (format) {
      case FixtureFormat.knockout:
      case FixtureFormat.league:
      case FixtureFormat.doubleElimination:
        return FixtureConfiguration(format: format);
      case FixtureFormat.groupStage:
        return FixtureConfiguration(format: format, groupCount: groupCount(teamCount));
      case FixtureFormat.groupKnockout:
        final groups = groupCount(teamCount);
        final smallest = groups == 0 ? 0 : teamCount ~/ groups;
        return FixtureConfiguration(
          format: format,
          groupCount: groups,
          qualifiersPerGroup: max(1, min(2, smallest - 1)),
        );
    }
  }

  static int groupCount(int teamCount) {
    return teamCount >= 12 ? 4 : 2;
  }

  /// Configuration problems for the current selection (empty = valid).
  static List<FixtureIssue> issues(FixtureConfiguration config, int teamCount) =>
      FixtureRules.checkConfiguration(config, teamCount);
}

/// RFC 4122 version-4 UUID (client-generated fixture ids).
abstract final class FixtureUuid {
  static String v4([Random? random]) {
    final rng = random ?? Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int from, int to) => bytes
        .sublist(from, to)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
  }
}
