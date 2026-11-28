import '../domain/fixture_configuration.dart';
import '../domain/fixture_enums.dart';
import 'seeding.dart';

enum FixtureIssueCode {
  tournamentNotFound,
  unauthorized,
  teamNotApproved,
  duplicateTeam,
  unknownTeam,
  missingTeam,
  invalidTeamCount,
  notEnoughApprovedTeams,
  invalidGroupConfig,
  emptyGroup,
  teamInMultipleGroups,
  invalidQualification,
  invalidKnockoutSlots,
  existingFixtureNeedsConfirmation,
  notConfirmed,
  invalidFixture,
  matchCountMismatch,
  duplicatePairing,
  roundTeamConflict,
  invalidBracketLink,
}

/// A machine-readable validation problem. The UI maps [code] to a Bangla /
/// English message (AppStrings); [params] carry numbers for the message.
class FixtureIssue {
  const FixtureIssue(this.code, [this.params = const <String, Object?>{}]);

  final FixtureIssueCode code;
  final Map<String, Object?> params;

  @override
  bool operator ==(Object other) =>
      other is FixtureIssue &&
      other.code == code &&
      _mapEquals(other.params, params);

  @override
  int get hashCode => Object.hash(code, Object.hashAllUnordered(params.keys));

  @override
  String toString() => 'FixtureIssue(${code.name}, $params)';

  static bool _mapEquals(Map<String, Object?> a, Map<String, Object?> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (!b.containsKey(entry.key) || b[entry.key] != entry.value) return false;
    }
    return true;
  }
}

/// A team as the registration system (Step 1.7) reports it.
class RegisteredTeam {
  const RegisteredTeam({required this.teamId, required this.status});

  final String teamId;

  /// Registration status string from the server. Only `approved` may play.
  final String status;
}

/// Every business rule of the Fixture Generator in one place.
///
/// The SQL migration mirrors the important ones. All methods are pure and
/// return the list of problems (empty = valid).
abstract final class FixtureRules {
  static const String approvedStatus = 'approved';
  static const Set<int> bracketTeamCounts = <int>{8, 16, 32};
  static const int minLeagueTeams = 3;
  static const int minGroupFormatTeams = 4;
  static const int maxTeams = 64;
  static const int maxGroups = 26;

  /// Rules 1, 2 and 16: tournament exists and the user may manage it.
  static List<FixtureIssue> checkAccess({
    required bool tournamentExists,
    required bool canManage,
  }) {
    if (!tournamentExists) {
      return const <FixtureIssue>[FixtureIssue(FixtureIssueCode.tournamentNotFound)];
    }
    if (!canManage) {
      return const <FixtureIssue>[FixtureIssue(FixtureIssueCode.unauthorized)];
    }
    return const <FixtureIssue>[];
  }

  /// Rules 3, 4, 19, 21: approved only, no duplicates, enough teams.
  static List<FixtureIssue> checkSelection(
    List<RegisteredTeam> selected,
    FixtureFormat format,
  ) {
    final issues = <FixtureIssue>[];
    final seen = <String>{};
    for (final team in selected) {
      if (team.status != approvedStatus) {
        issues.add(FixtureIssue(
          FixtureIssueCode.teamNotApproved,
          <String, Object?>{'teamId': team.teamId},
        ));
      }
      if (!seen.add(team.teamId)) {
        issues.add(FixtureIssue(
          FixtureIssueCode.duplicateTeam,
          <String, Object?>{'teamId': team.teamId},
        ));
      }
    }
    final count = seen.length;
    if (count < minTeams(format)) {
      issues.add(FixtureIssue(
        FixtureIssueCode.notEnoughApprovedTeams,
        <String, Object?>{'have': count, 'need': minTeams(format)},
      ));
    }
    return issues;
  }

  static int minTeams(FixtureFormat format) {
    switch (format) {
      case FixtureFormat.knockout:
      case FixtureFormat.doubleElimination:
        return bracketTeamCounts.reduce((a, b) => a < b ? a : b);
      case FixtureFormat.league:
        return minLeagueTeams;
      case FixtureFormat.groupStage:
      case FixtureFormat.groupKnockout:
        return minGroupFormatTeams;
    }
  }

  static int maxTeamsFor(FixtureFormat format) {
    return format.isBracket
        ? bracketTeamCounts.reduce((a, b) => a > b ? a : b)
        : maxTeams;
  }

  /// Rules 5, 6, 9, 11, 13: team count and settings are valid for the format.
  static List<FixtureIssue> checkConfiguration(
    FixtureConfiguration config,
    int teamCount,
  ) {
    final format = config.format;
    final min = minTeams(format);
    final max = maxTeamsFor(format);
    if (teamCount < min) {
      return <FixtureIssue>[
        FixtureIssue(
          FixtureIssueCode.notEnoughApprovedTeams,
          <String, Object?>{'have': teamCount, 'need': min},
        ),
      ];
    }
    if (teamCount > max ||
        (format.isBracket && !bracketTeamCounts.contains(teamCount))) {
      return <FixtureIssue>[
        FixtureIssue(
          FixtureIssueCode.invalidTeamCount,
          <String, Object?>{'count': teamCount, 'min': min, 'max': max},
        ),
      ];
    }
    if (!format.hasGroups) return const <FixtureIssue>[];

    final groups = config.groupCount;
    if (groups == null || groups < 2 || groups > maxGroups) {
      return const <FixtureIssue>[FixtureIssue(FixtureIssueCode.invalidGroupConfig)];
    }
    final smallest = teamCount ~/ groups;
    if (smallest < 2) {
      return <FixtureIssue>[
        FixtureIssue(
          FixtureIssueCode.invalidGroupConfig,
          <String, Object?>{'groups': groups, 'teams': teamCount},
        ),
      ];
    }
    if (format == FixtureFormat.groupKnockout) {
      return checkQualification(
        groupCount: groups,
        qualifiersPerGroup: config.qualifiersPerGroup,
        smallestGroupSize: smallest,
      );
    }
    return const <FixtureIssue>[];
  }

  /// Rules 11 and 13 for Group + Knockout: qualifiers must be mathematically
  /// valid and fill a knockout bracket exactly (no more, no fewer slots).
  static List<FixtureIssue> checkQualification({
    required int groupCount,
    required int? qualifiersPerGroup,
    required int smallestGroupSize,
  }) {
    final q = qualifiersPerGroup;
    if (q == null || q < 1 || q >= smallestGroupSize) {
      return <FixtureIssue>[
        FixtureIssue(
          FixtureIssueCode.invalidQualification,
          <String, Object?>{'qualifiers': q, 'smallestGroup': smallestGroupSize},
        ),
      ];
    }
    final slots = groupCount * q;
    if (slots < 2 || slots > 64 || !Seeding.isPowerOfTwo(slots)) {
      return <FixtureIssue>[
        FixtureIssue(
          FixtureIssueCode.invalidKnockoutSlots,
          <String, Object?>{'slots': slots},
        ),
      ];
    }
    return const <FixtureIssue>[];
  }

  /// Rules 8, 9, 10 for manual group assignment. [groups] holds team ids per
  /// group; [selectedTeamIds] is the full selection.
  static List<FixtureIssue> checkGroupAssignment(
    List<List<String>> groups,
    Set<String> selectedTeamIds,
    FixtureConfiguration config,
  ) {
    final issues = <FixtureIssue>[];
    if (groups.length != config.groupCount) {
      issues.add(FixtureIssue(
        FixtureIssueCode.invalidGroupConfig,
        <String, Object?>{'expected': config.groupCount, 'actual': groups.length},
      ));
    }
    final seen = <String>{};
    var smallest = 1 << 30;
    for (final group in groups) {
      if (group.isEmpty) {
        issues.add(const FixtureIssue(FixtureIssueCode.emptyGroup));
      } else if (group.length < 2) {
        issues.add(const FixtureIssue(FixtureIssueCode.invalidGroupConfig));
      }
      if (group.length < smallest) smallest = group.length;
      for (final id in group) {
        if (!selectedTeamIds.contains(id)) {
          issues.add(FixtureIssue(
            FixtureIssueCode.unknownTeam,
            <String, Object?>{'teamId': id},
          ));
        } else if (!seen.add(id)) {
          issues.add(FixtureIssue(
            FixtureIssueCode.teamInMultipleGroups,
            <String, Object?>{'teamId': id},
          ));
        }
      }
    }
    for (final id in selectedTeamIds.difference(seen)) {
      issues.add(FixtureIssue(
        FixtureIssueCode.missingTeam,
        <String, Object?>{'teamId': id},
      ));
    }
    final groupCount = config.groupCount;
    if (config.format == FixtureFormat.groupKnockout &&
        groupCount != null &&
        groups.isNotEmpty &&
        smallest >= 1) {
      issues.addAll(checkQualification(
        groupCount: groupCount,
        qualifiersPerGroup: config.qualifiersPerGroup,
        smallestGroupSize: smallest,
      ));
    }
    return issues;
  }

  /// Manual arrangement (rule 7/8): the ordered team list must be exactly the
  /// selected set, with no duplicates and none missing.
  static List<FixtureIssue> checkArrangement(
    List<String> orderedTeamIds,
    Set<String> selectedTeamIds,
  ) {
    final issues = <FixtureIssue>[];
    final seen = <String>{};
    for (final id in orderedTeamIds) {
      if (!selectedTeamIds.contains(id)) {
        issues.add(FixtureIssue(
          FixtureIssueCode.unknownTeam,
          <String, Object?>{'teamId': id},
        ));
      } else if (!seen.add(id)) {
        issues.add(FixtureIssue(
          FixtureIssueCode.duplicateTeam,
          <String, Object?>{'teamId': id},
        ));
      }
    }
    for (final id in selectedTeamIds.difference(seen)) {
      issues.add(FixtureIssue(
        FixtureIssueCode.missingTeam,
        <String, Object?>{'teamId': id},
      ));
    }
    return issues;
  }

  /// Rules 17, 18, 20: explicit confirmation before saving, and an existing
  /// fixture is only replaced after a second explicit confirmation.
  static List<FixtureIssue> checkSave({
    required bool organizerConfirmed,
    required bool hasConfirmedFixture,
    required bool replaceConfirmed,
  }) {
    if (!organizerConfirmed) {
      return const <FixtureIssue>[FixtureIssue(FixtureIssueCode.notConfirmed)];
    }
    if (hasConfirmedFixture && !replaceConfirmed) {
      return const <FixtureIssue>[
        FixtureIssue(FixtureIssueCode.existingFixtureNeedsConfirmation),
      ];
    }
    return const <FixtureIssue>[];
  }

  /// Number of matches a format must contain (used by validator and tests).
  static int expectedMatchCount({
    required FixtureFormat format,
    required int teamCount,
    required RoundRobinType roundRobin,
    int? groupCount,
    int? qualifiersPerGroup,
    bool resetFinal = false,
  }) {
    switch (format) {
      case FixtureFormat.knockout:
        return teamCount - 1;
      case FixtureFormat.doubleElimination:
        return 2 * teamCount - 2 + (resetFinal ? 1 : 0);
      case FixtureFormat.league:
        return teamCount * (teamCount - 1) ~/ 2 * roundRobin.cycles;
      case FixtureFormat.groupStage:
      case FixtureFormat.groupKnockout:
        final groups = groupCount ?? 0;
        if (groups < 1) return 0;
        final base = teamCount ~/ groups;
        final extra = teamCount % groups;
        var total = 0;
        for (var g = 0; g < groups; g++) {
          final size = base + (g < extra ? 1 : 0);
          total += size * (size - 1) ~/ 2 * roundRobin.cycles;
        }
        if (format == FixtureFormat.groupKnockout) {
          total += groups * (qualifiersPerGroup ?? 0) - 1;
        }
        return total;
    }
  }
}
