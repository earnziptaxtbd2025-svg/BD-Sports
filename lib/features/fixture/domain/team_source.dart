import 'fixture_enums.dart';
import 'json_read.dart';

/// Where a match slot gets its team from. Slots filled later (previous match
/// winner/loser, group position) have no team id yet; match results are NOT
/// part of Step 1.8, these are only the relationships for Steps 1.9 / 1.12.
class TeamSource {
  const TeamSource.team(String this.teamId)
      : type = SourceType.team,
        matchId = null,
        groupId = null,
        position = null;

  const TeamSource.winnerOf(String this.matchId)
      : type = SourceType.winnerOf,
        teamId = null,
        groupId = null,
        position = null;

  const TeamSource.loserOf(String this.matchId)
      : type = SourceType.loserOf,
        teamId = null,
        groupId = null,
        position = null;

  /// [position] is 1-based (1 = group winner, 2 = runner-up, ...).
  const TeamSource.groupPosition(String this.groupId, int this.position)
      : type = SourceType.groupPosition,
        teamId = null,
        matchId = null;

  final SourceType type;
  final String? teamId;
  final String? matchId;
  final String? groupId;
  final int? position;

  bool get isDirectTeam => type == SourceType.team;

  Map<String, Object?> toJson() => <String, Object?>{
        'type': type.wire,
        if (teamId != null) 'teamId': teamId,
        if (matchId != null) 'matchId': matchId,
        if (groupId != null) 'groupId': groupId,
        if (position != null) 'position': position,
      };

  factory TeamSource.fromJson(Object? raw) {
    final json = JsonRead.map(raw, 'team source');
    final type = JsonRead.enumValue(json, 'type', SourceType.tryParse);
    switch (type) {
      case SourceType.team:
        return TeamSource.team(JsonRead.string(json, 'teamId'));
      case SourceType.winnerOf:
        return TeamSource.winnerOf(JsonRead.string(json, 'matchId'));
      case SourceType.loserOf:
        return TeamSource.loserOf(JsonRead.string(json, 'matchId'));
      case SourceType.groupPosition:
        final position = JsonRead.integer(json, 'position');
        if (position < 1) {
          throw FixtureParseException('"position" must be 1 or more');
        }
        return TeamSource.groupPosition(
          JsonRead.string(json, 'groupId'),
          position,
        );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is TeamSource &&
      other.type == type &&
      other.teamId == teamId &&
      other.matchId == matchId &&
      other.groupId == groupId &&
      other.position == position;

  @override
  int get hashCode => Object.hash(type, teamId, matchId, groupId, position);

  @override
  String toString() => 'TeamSource(${toJson()})';
}
