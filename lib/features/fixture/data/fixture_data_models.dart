import '../domain/fixture.dart';
import '../domain/fixture_configuration.dart';
import '../domain/fixture_enums.dart';
import '../domain/fixture_models.dart';
import '../domain/json_read.dart';

/// A tournament the current user may manage (what the picker and dashboard
/// show). Only public, non-sensitive fields.
class ManagedTournament {
  const ManagedTournament({
    required this.id,
    required this.name,
    required this.sport,
    required this.status,
    required this.registrationStatus,
    required this.approvedTeams,
    this.logoUrl,
    this.location,
    this.startDate,
    this.endDate,
    this.teamLimit,
  });

  final String id;
  final String name;

  /// `football` or `cricket`.
  final String sport;
  final String status;
  final String registrationStatus;
  final int approvedTeams;
  final String? logoUrl;
  final String? location;
  final DateTime? startDate;
  final DateTime? endDate;
  final int? teamLimit;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'name': name,
        'sport': sport,
        'status': status,
        'registrationStatus': registrationStatus,
        'approvedTeams': approvedTeams,
        'logoUrl': logoUrl,
        'location': location,
        'startDate': startDate?.toUtc().toIso8601String(),
        'endDate': endDate?.toUtc().toIso8601String(),
        'teamLimit': teamLimit,
      };

  factory ManagedTournament.fromJson(Object? raw) {
    final json = JsonRead.map(raw, 'tournament');
    DateTime? date(String key) {
      final v = json[key];
      return v is String ? DateTime.tryParse(v)?.toUtc() : null;
    }

    return ManagedTournament(
      id: JsonRead.string(json, 'id'),
      name: JsonRead.string(json, 'name'),
      sport: JsonRead.stringOrNull(json, 'sport') ?? 'football',
      status: JsonRead.stringOrNull(json, 'status') ?? '',
      registrationStatus: JsonRead.stringOrNull(json, 'registrationStatus') ?? '',
      approvedTeams: JsonRead.integerOrNull(json, 'approvedTeams') ?? 0,
      logoUrl: JsonRead.stringOrNull(json, 'logoUrl'),
      location: JsonRead.stringOrNull(json, 'location'),
      startDate: date('startDate'),
      endDate: date('endDate'),
      teamLimit: JsonRead.integerOrNull(json, 'teamLimit'),
    );
  }
}

/// A team whose registration was APPROVED by the server (Step 1.7). Private
/// contact data (phone, email) is deliberately not part of this model.
class ApprovedTeam {
  const ApprovedTeam({
    required this.teamId,
    required this.name,
    this.logoPath,
    this.location,
    this.captainName,
    this.playerCount,
  });

  final String teamId;
  final String name;
  final String? logoPath;
  final String? location;
  final String? captainName;
  final int? playerCount;

  FixtureTeam toFixtureTeam(int seed) => FixtureTeam(
        teamId: teamId,
        teamName: name,
        logoPath: logoPath,
        seed: seed,
        position: seed - 1,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'teamId': teamId,
        'name': name,
        'logoPath': logoPath,
        'location': location,
        'captainName': captainName,
        'playerCount': playerCount,
      };

  factory ApprovedTeam.fromJson(Object? raw) {
    final json = JsonRead.map(raw, 'team');
    return ApprovedTeam(
      teamId: JsonRead.string(json, 'teamId'),
      name: JsonRead.string(json, 'name'),
      logoPath: JsonRead.stringOrNull(json, 'logoPath'),
      location: JsonRead.stringOrNull(json, 'location'),
      captainName: JsonRead.stringOrNull(json, 'captainName'),
      playerCount: JsonRead.integerOrNull(json, 'playerCount'),
    );
  }
}

/// Unsaved work of the wizard, persisted locally so it survives restarts.
class FixtureDraft {
  const FixtureDraft({
    required this.tournamentId,
    required this.selectedTeamIds,
    required this.orderedTeamIds,
    required this.updatedAt,
    this.format,
    this.configuration,
    this.groups,
    this.plan,
    this.fixtureId,
  });

  final String tournamentId;
  final List<String> selectedTeamIds;
  final List<String> orderedTeamIds;
  final FixtureFormat? format;
  final FixtureConfiguration? configuration;
  final List<List<String>>? groups;
  final FixturePlan? plan;
  final String? fixtureId;
  final DateTime updatedAt;

  Map<String, Object?> toJson() => <String, Object?>{
        'tournamentId': tournamentId,
        'selectedTeamIds': selectedTeamIds,
        'orderedTeamIds': orderedTeamIds,
        'format': format?.wire,
        'configuration': configuration?.toJson(),
        'groups': groups,
        'plan': plan?.toJson(),
        'fixtureId': fixtureId,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory FixtureDraft.fromJson(Object? raw) {
    final json = JsonRead.map(raw, 'draft');
    final groups = json['groups'];
    return FixtureDraft(
      tournamentId: JsonRead.string(json, 'tournamentId'),
      selectedTeamIds: JsonRead.stringList(json, 'selectedTeamIds'),
      orderedTeamIds: JsonRead.stringList(json, 'orderedTeamIds'),
      format: FixtureFormat.tryParse(json['format']),
      configuration: json['configuration'] == null
          ? null
          : FixtureConfiguration.fromJson(json['configuration']),
      groups: groups is List
          ? <List<String>>[
              for (final g in groups)
                if (g is List) <String>[for (final id in g) id.toString()],
            ]
          : null,
      plan: json['plan'] == null ? null : FixturePlan.fromJson(json['plan']),
      fixtureId: JsonRead.stringOrNull(json, 'fixtureId'),
      updatedAt: JsonRead.dateTime(json, 'updatedAt'),
    );
  }

  static FixtureDraft? tryFromJson(Object? raw) =>
      JsonRead.guard(() => FixtureDraft.fromJson(raw));
}

enum FixtureSyncState { synced, pending, syncing, failed }

/// Synchronisation status of a tournament's fixture. A local fixture is only
/// reported as `synced` after the server confirmed it.
class FixtureSyncInfo {
  const FixtureSyncInfo(this.state, {this.errorCode, this.pendingCount = 0});

  static const FixtureSyncInfo idle = FixtureSyncInfo(FixtureSyncState.synced);

  final FixtureSyncState state;

  /// Server rejection code (`existing_fixture`, `team_not_approved`, ...).
  final String? errorCode;
  final int pendingCount;

  @override
  bool operator ==(Object other) =>
      other is FixtureSyncInfo &&
      other.state == state &&
      other.errorCode == errorCode &&
      other.pendingCount == pendingCount;

  @override
  int get hashCode => Object.hash(state, errorCode, pendingCount);
}
