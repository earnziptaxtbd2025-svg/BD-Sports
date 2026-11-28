import '../domain/fixture.dart';
import '../domain/fixture_enums.dart';
import '../domain/fixture_models.dart';
import '../domain/team_source.dart';
import 'fixture_rules.dart';
import 'seeding.dart';

/// Structural validation of a complete [FixturePlan] (rules 4, 8-15, 22).
/// Used after generation, after manual edits, and before saving. The SQL
/// migration repeats the essential checks on the server.
abstract final class FixtureValidator {
  static List<FixtureIssue> validate(FixturePlan plan) {
    final issues = <FixtureIssue>[];
    void add(FixtureIssueCode code, [Map<String, Object?> params = const {}]) =>
        issues.add(FixtureIssue(code, params));

    final fixture = plan.fixture;
    final teamIds = <String>{};
    for (final team in plan.teams) {
      if (!teamIds.add(team.teamId)) {
        add(FixtureIssueCode.duplicateTeam, {'teamId': team.teamId});
      }
    }
    final matches = plan.allMatches.toList(growable: false);
    if (fixture.totalTeams != plan.teams.length ||
        fixture.totalMatches != matches.length ||
        fixture.totalRounds != plan.rounds.length) {
      add(FixtureIssueCode.invalidFixture, {'reason': 'totals'});
    }

    final byId = <String, FixtureMatch>{};
    final numbers = <int>{};
    for (final m in matches) {
      if (byId.containsKey(m.id) || !numbers.add(m.matchNumber)) {
        add(FixtureIssueCode.invalidFixture, {'reason': 'duplicate match'});
      }
      byId[m.id] = m;
    }
    for (var i = 1; i <= matches.length; i++) {
      if (!numbers.contains(i)) {
        add(FixtureIssueCode.invalidFixture, {'reason': 'match numbering'});
        break;
      }
    }

    _checkSlotsAndLinks(matches, byId, teamIds, add);
    _checkRounds(plan, add);
    _checkFormat(plan, matches, teamIds, add);
    return issues;
  }

  static void _checkSlotsAndLinks(
    List<FixtureMatch> matches,
    Map<String, FixtureMatch> byId,
    Set<String> teamIds,
    void Function(FixtureIssueCode, [Map<String, Object?>]) add,
  ) {
    int incoming(FixtureMatch target, SourceType type, String matchId) {
      var count = 0;
      for (final s in <TeamSource>[target.teamASource, target.teamBSource]) {
        if (s.type == type && s.matchId == matchId) count++;
      }
      return count;
    }

    for (final m in matches) {
      for (final entry in <MapEntry<TeamSource, String?>>[
        MapEntry(m.teamASource, m.teamAId),
        MapEntry(m.teamBSource, m.teamBId),
      ]) {
        final source = entry.key;
        final teamId = entry.value;
        if (source.isDirectTeam) {
          if (teamId != source.teamId || !teamIds.contains(teamId)) {
            add(FixtureIssueCode.unknownTeam, {'teamId': source.teamId});
          }
        } else if (teamId != null) {
          add(FixtureIssueCode.invalidBracketLink, {'match': m.matchNumber});
        }
        if (source.type == SourceType.winnerOf ||
            source.type == SourceType.loserOf) {
          final from = byId[source.matchId];
          final pointer = source.type == SourceType.winnerOf
              ? from?.winnerNextMatchId
              : from?.loserNextMatchId;
          if (from == null || pointer != m.id || from.matchNumber >= m.matchNumber) {
            add(FixtureIssueCode.invalidBracketLink, {'match': m.matchNumber});
          }
        }
      }
      if (m.teamAId != null && m.teamAId == m.teamBId) {
        add(FixtureIssueCode.duplicatePairing, {'match': m.matchNumber});
      }
      final winnerTarget = m.winnerNextMatchId;
      if (winnerTarget != null) {
        final target = byId[winnerTarget];
        if (target == null ||
            target.matchNumber <= m.matchNumber ||
            incoming(target, SourceType.winnerOf, m.id) != 1) {
          add(FixtureIssueCode.invalidBracketLink, {'match': m.matchNumber});
        }
      }
      final loserTarget = m.loserNextMatchId;
      if (loserTarget != null) {
        final target = byId[loserTarget];
        if (target == null ||
            target.matchNumber <= m.matchNumber ||
            incoming(target, SourceType.loserOf, m.id) != 1) {
          add(FixtureIssueCode.invalidBracketLink, {'match': m.matchNumber});
        }
      }
    }
  }

  /// No team may play twice (or play and rest) in the same round.
  static void _checkRounds(
    FixturePlan plan,
    void Function(FixtureIssueCode, [Map<String, Object?>]) add,
  ) {
    final roundNumbers = <int>{};
    for (final round in plan.rounds) {
      if (!roundNumbers.add(round.roundNumber)) {
        add(FixtureIssueCode.invalidFixture, {'reason': 'round numbering'});
      }
      final used = <String>{};
      for (final m in round.matches) {
        if (m.roundId != round.id) {
          add(FixtureIssueCode.invalidFixture, {'reason': 'round link'});
        }
        for (final id in <String?>[m.teamAId, m.teamBId]) {
          if (id != null && !used.add(id)) {
            add(FixtureIssueCode.roundTeamConflict, {
              'round': round.roundNumber,
              'teamId': id,
            });
          }
        }
      }
      for (final id in round.byeTeamIds) {
        if (!used.add(id)) {
          add(FixtureIssueCode.roundTeamConflict, {
            'round': round.roundNumber,
            'teamId': id,
          });
        }
      }
    }
  }

  static void _checkFormat(
    FixturePlan plan,
    List<FixtureMatch> matches,
    Set<String> teamIds,
    void Function(FixtureIssueCode, [Map<String, Object?>]) add,
  ) {
    final config = plan.fixture.configuration;
    final n = plan.teams.length;
    switch (plan.fixture.format) {
      case FixtureFormat.knockout:
        if (matches.length != n - 1 ||
            !Seeding.isPowerOfTwo(n) ||
            plan.rounds.length != Seeding.log2(n)) {
          add(FixtureIssueCode.matchCountMismatch, {'expected': n - 1});
        }
        _checkFirstRoundUsesEveryTeam(plan, teamIds, add);
      case FixtureFormat.doubleElimination:
        final expected = FixtureRules.expectedMatchCount(
          format: FixtureFormat.doubleElimination,
          teamCount: n,
          roundRobin: config.roundRobin,
          resetFinal: config.enableResetFinal,
        );
        final hasReset = matches.any((m) => m.bracketType == BracketType.resetFinal);
        if (matches.length != expected ||
            hasReset != config.enableResetFinal ||
            matches.where((m) => m.bracketType == BracketType.grandFinal).length != 1) {
          add(FixtureIssueCode.matchCountMismatch, {'expected': expected});
        }
        _checkFirstRoundUsesEveryTeam(plan, teamIds, add);
      case FixtureFormat.league:
        _checkRoundRobin(matches, teamIds, config.roundRobin, add);
      case FixtureFormat.groupStage:
      case FixtureFormat.groupKnockout:
        _checkGroups(plan, matches, add);
    }
  }

  static void _checkFirstRoundUsesEveryTeam(
    FixturePlan plan,
    Set<String> teamIds,
    void Function(FixtureIssueCode, [Map<String, Object?>]) add,
  ) {
    if (plan.rounds.isEmpty) {
      add(FixtureIssueCode.invalidFixture, {'reason': 'no rounds'});
      return;
    }
    final placed = <String>{};
    for (final m in plan.rounds.first.matches) {
      for (final id in <String?>[m.teamAId, m.teamBId]) {
        if (id != null) placed.add(id);
      }
    }
    if (placed.length != teamIds.length || !placed.containsAll(teamIds)) {
      add(FixtureIssueCode.missingTeam);
    }
  }

  /// Every pair meets exactly `cycles` times; for a double round-robin each
  /// ordered (home, away) pairing appears once.
  static void _checkRoundRobin(
    List<FixtureMatch> matches,
    Set<String> teamIds,
    RoundRobinType type,
    void Function(FixtureIssueCode, [Map<String, Object?>]) add,
  ) {
    final n = teamIds.length;
    final expected = n * (n - 1) ~/ 2 * type.cycles;
    if (matches.length != expected) {
      add(FixtureIssueCode.matchCountMismatch, {'expected': expected});
    }
    final ordered = <String, int>{};
    final unordered = <String, int>{};
    for (final m in matches) {
      final a = m.teamAId;
      final b = m.teamBId;
      if (a == null || b == null) {
        add(FixtureIssueCode.invalidFixture, {'reason': 'placeholder in league'});
        continue;
      }
      ordered['$a>$b'] = (ordered['$a>$b'] ?? 0) + 1;
      final key = a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';
      unordered[key] = (unordered[key] ?? 0) + 1;
    }
    if (unordered.length != n * (n - 1) ~/ 2 ||
        unordered.values.any((c) => c != type.cycles) ||
        ordered.values.any((c) => c != 1 && type == RoundRobinType.double)) {
      add(FixtureIssueCode.duplicatePairing);
    }
  }

  static void _checkGroups(
    FixturePlan plan,
    List<FixtureMatch> matches,
    void Function(FixtureIssueCode, [Map<String, Object?>]) add,
  ) {
    final config = plan.fixture.configuration;
    final inGroup = <String>{};
    final groupIds = <String>{};
    var expectedGroupMatches = 0;
    var smallest = 1 << 30;
    for (final group in plan.groups) {
      groupIds.add(group.id);
      if (group.teamIds.isEmpty) add(FixtureIssueCode.emptyGroup);
      for (final id in group.teamIds) {
        if (!inGroup.add(id)) {
          add(FixtureIssueCode.teamInMultipleGroups, {'teamId': id});
        }
      }
      final size = group.teamIds.length;
      if (size < smallest) smallest = size;
      expectedGroupMatches += size * (size - 1) ~/ 2 * config.roundRobin.cycles;
      final groupMatches = matches.where((m) => m.groupId == group.id).toList();
      final ids = group.teamIds.toSet();
      _checkRoundRobin(
        groupMatches,
        ids,
        config.roundRobin,
        add,
      );
    }
    if (inGroup.length != plan.teams.length) {
      add(FixtureIssueCode.missingTeam);
    }
    if (config.groupCount != plan.groups.length) {
      add(FixtureIssueCode.invalidGroupConfig);
    }
    final groupMatchCount = matches.where((m) => m.groupId != null).length;
    if (groupMatchCount != expectedGroupMatches) {
      add(FixtureIssueCode.matchCountMismatch, {'expected': expectedGroupMatches});
    }
    if (plan.fixture.format != FixtureFormat.groupKnockout) return;

    final q = config.qualifiersPerGroup ?? 0;
    final slots = plan.groups.length * q;
    final knockout = matches.where((m) => m.groupId == null).toList();
    final placeholders = <String>{};
    for (final m in knockout) {
      for (final s in <TeamSource>[m.teamASource, m.teamBSource]) {
        if (s.type == SourceType.groupPosition) {
          if (!groupIds.contains(s.groupId) || (s.position ?? 0) > q) {
            add(FixtureIssueCode.invalidKnockoutSlots);
          }
          placeholders.add('${s.groupId}#${s.position}');
        } else if (s.isDirectTeam) {
          add(FixtureIssueCode.invalidKnockoutSlots);
        }
      }
    }
    final qualifies = FixtureRules.checkQualification(
      groupCount: plan.groups.length,
      qualifiersPerGroup: q,
      smallestGroupSize: smallest,
    );
    if (qualifies.isNotEmpty ||
        placeholders.length != slots ||
        knockout.length != slots - 1) {
      add(FixtureIssueCode.invalidKnockoutSlots, {'slots': slots});
    }
  }
}
