import 'fixture_enums.dart';
import 'json_read.dart';
import 'team_source.dart';

class FixtureTeam {
  const FixtureTeam({
    required this.teamId,
    required this.teamName,
    required this.seed,
    this.logoPath,
    this.groupId,
    this.position = 0,
  });

  final String teamId;
  final String teamName;
  final String? logoPath;

  /// Registration/selection order, 1-based. Kept stable across re-arranging.
  final int seed;
  final String? groupId;

  /// 0-based slot in the arrangement (bracket slot, or index inside the group).
  final int position;

  FixtureTeam copyWith({String? groupId, int? position, int? seed}) {
    return FixtureTeam(
      teamId: teamId,
      teamName: teamName,
      logoPath: logoPath,
      seed: seed ?? this.seed,
      groupId: groupId ?? this.groupId,
      position: position ?? this.position,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'teamId': teamId,
        'teamName': teamName,
        'logoPath': logoPath,
        'seed': seed,
        'groupId': groupId,
        'position': position,
      };

  factory FixtureTeam.fromJson(Object? raw) {
    final json = JsonRead.map(raw, 'fixture team');
    final seed = JsonRead.integer(json, 'seed');
    final position = JsonRead.integer(json, 'position');
    if (seed < 1 || position < 0) {
      throw FixtureParseException('team seed/position out of range');
    }
    return FixtureTeam(
      teamId: JsonRead.string(json, 'teamId'),
      teamName: JsonRead.string(json, 'teamName'),
      logoPath: JsonRead.stringOrNull(json, 'logoPath'),
      seed: seed,
      groupId: JsonRead.stringOrNull(json, 'groupId'),
      position: position,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FixtureTeam &&
      other.teamId == teamId &&
      other.teamName == teamName &&
      other.logoPath == logoPath &&
      other.seed == seed &&
      other.groupId == groupId &&
      other.position == position;

  @override
  int get hashCode =>
      Object.hash(teamId, teamName, logoPath, seed, groupId, position);
}

class FixtureGroup {
  const FixtureGroup({
    required this.id,
    required this.name,
    required this.teamIds,
    required this.groupOrder,
  });

  final String id;

  /// Letter label ("A", "B", ...). The UI renders it as "Group A" / "গ্রুপ A".
  final String name;
  final List<String> teamIds;
  final int groupOrder;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'teamIds': teamIds,
        'groupOrder': groupOrder,
      };

  factory FixtureGroup.fromJson(Object? raw) {
    final json = JsonRead.map(raw, 'fixture group');
    return FixtureGroup(
      id: JsonRead.string(json, 'id'),
      name: JsonRead.string(json, 'name'),
      teamIds: JsonRead.stringList(json, 'teamIds'),
      groupOrder: JsonRead.integer(json, 'groupOrder'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FixtureGroup &&
      other.id == id &&
      other.name == name &&
      other.groupOrder == groupOrder &&
      listEquals(other.teamIds, teamIds);

  @override
  int get hashCode => Object.hash(id, name, groupOrder, Object.hashAll(teamIds));
}

/// One match slot. Contains NO result data (Step 1.9 / 1.12).
class FixtureMatch {
  const FixtureMatch({
    required this.id,
    required this.fixtureId,
    required this.roundId,
    required this.matchNumber,
    required this.teamASource,
    required this.teamBSource,
    required this.bracketType,
    required this.matchOrder,
    this.teamAId,
    this.teamBId,
    this.winnerNextMatchId,
    this.loserNextMatchId,
    this.groupId,
  });

  final String id;
  final String fixtureId;
  final String roundId;

  /// Unique, 1-based, increasing in round order.
  final int matchNumber;

  /// Null while the slot is a placeholder (qualification / previous match).
  final String? teamAId;
  final String? teamBId;
  final TeamSource teamASource;
  final TeamSource teamBSource;
  final String? winnerNextMatchId;
  final String? loserNextMatchId;
  final String? groupId;
  final BracketType bracketType;

  /// 0-based position inside the round (bracket position).
  final int matchOrder;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'fixtureId': fixtureId,
        'roundId': roundId,
        'matchNumber': matchNumber,
        'teamAId': teamAId,
        'teamBId': teamBId,
        'teamASource': teamASource.toJson(),
        'teamBSource': teamBSource.toJson(),
        'winnerNextMatchId': winnerNextMatchId,
        'loserNextMatchId': loserNextMatchId,
        'groupId': groupId,
        'bracketType': bracketType.wire,
        'matchOrder': matchOrder,
      };

  factory FixtureMatch.fromJson(Object? raw) {
    final json = JsonRead.map(raw, 'fixture match');
    final number = JsonRead.integer(json, 'matchNumber');
    final order = JsonRead.integer(json, 'matchOrder');
    if (number < 1 || order < 0) {
      throw FixtureParseException('match number/order out of range');
    }
    return FixtureMatch(
      id: JsonRead.string(json, 'id'),
      fixtureId: JsonRead.string(json, 'fixtureId'),
      roundId: JsonRead.string(json, 'roundId'),
      matchNumber: number,
      teamAId: JsonRead.stringOrNull(json, 'teamAId'),
      teamBId: JsonRead.stringOrNull(json, 'teamBId'),
      teamASource: TeamSource.fromJson(json['teamASource']),
      teamBSource: TeamSource.fromJson(json['teamBSource']),
      winnerNextMatchId: JsonRead.stringOrNull(json, 'winnerNextMatchId'),
      loserNextMatchId: JsonRead.stringOrNull(json, 'loserNextMatchId'),
      groupId: JsonRead.stringOrNull(json, 'groupId'),
      bracketType: JsonRead.enumValue(json, 'bracketType', BracketType.tryParse),
      matchOrder: order,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FixtureMatch &&
      other.id == id &&
      other.fixtureId == fixtureId &&
      other.roundId == roundId &&
      other.matchNumber == matchNumber &&
      other.teamAId == teamAId &&
      other.teamBId == teamBId &&
      other.teamASource == teamASource &&
      other.teamBSource == teamBSource &&
      other.winnerNextMatchId == winnerNextMatchId &&
      other.loserNextMatchId == loserNextMatchId &&
      other.groupId == groupId &&
      other.bracketType == bracketType &&
      other.matchOrder == matchOrder;

  @override
  int get hashCode => Object.hash(
        id,
        fixtureId,
        roundId,
        matchNumber,
        teamAId,
        teamBId,
        teamASource,
        teamBSource,
        winnerNextMatchId,
        loserNextMatchId,
        groupId,
        bracketType,
        matchOrder,
      );
}

class FixtureRound {
  const FixtureRound({
    required this.id,
    required this.fixtureId,
    required this.name,
    required this.roundNumber,
    required this.stage,
    required this.matches,
    this.byeTeamIds = const <String>[],
  });

  final String id;
  final String fixtureId;

  /// Stable machine key (e.g. `quarter_final`, `matchday_3`, `lb_r2`,
  /// `grand_final`). The UI localises it; it is never shown raw.
  final String name;

  /// Unique, 1-based, increasing across the whole fixture.
  final int roundNumber;
  final FixtureStage stage;
  final List<FixtureMatch> matches;

  /// Teams resting this round (odd team counts in league / group rounds).
  final List<String> byeTeamIds;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'fixtureId': fixtureId,
        'name': name,
        'roundNumber': roundNumber,
        'stage': stage.wire,
        'matches': matches.map((m) => m.toJson()).toList(),
        'byeTeamIds': byeTeamIds,
      };

  factory FixtureRound.fromJson(Object? raw) {
    final json = JsonRead.map(raw, 'fixture round');
    final number = JsonRead.integer(json, 'roundNumber');
    if (number < 1) throw FixtureParseException('round number out of range');
    return FixtureRound(
      id: JsonRead.string(json, 'id'),
      fixtureId: JsonRead.string(json, 'fixtureId'),
      name: JsonRead.string(json, 'name'),
      roundNumber: number,
      stage: JsonRead.enumValue(json, 'stage', FixtureStage.tryParse),
      matches: JsonRead.list(json, 'matches')
          .map(FixtureMatch.fromJson)
          .toList(growable: false),
      byeTeamIds: JsonRead.stringList(json, 'byeTeamIds'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FixtureRound &&
      other.id == id &&
      other.fixtureId == fixtureId &&
      other.name == name &&
      other.roundNumber == roundNumber &&
      other.stage == stage &&
      listEquals(other.matches, matches) &&
      listEquals(other.byeTeamIds, byeTeamIds);

  @override
  int get hashCode => Object.hash(
        id,
        fixtureId,
        name,
        roundNumber,
        stage,
        Object.hashAll(matches),
        Object.hashAll(byeTeamIds),
      );
}
