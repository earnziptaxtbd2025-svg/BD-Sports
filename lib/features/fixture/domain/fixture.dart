import 'fixture_configuration.dart';
import 'fixture_enums.dart';
import 'fixture_models.dart';
import 'json_read.dart';

/// Fixture header (one row of `tournament_fixtures`).
class Fixture {
  const Fixture({
    required this.id,
    required this.tournamentId,
    required this.format,
    required this.status,
    required this.totalTeams,
    required this.totalMatches,
    required this.totalRounds,
    required this.version,
    required this.configuration,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String tournamentId;
  final FixtureFormat format;
  final FixtureStatus status;
  final int totalTeams;
  final int totalMatches;
  final int totalRounds;
  final int version;
  final FixtureConfiguration configuration;

  /// Informational only. The server uses `auth.uid()` and ignores this value.
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  Fixture copyWith({
    FixtureStatus? status,
    int? version,
    DateTime? updatedAt,
  }) {
    return Fixture(
      id: id,
      tournamentId: tournamentId,
      format: format,
      status: status ?? this.status,
      totalTeams: totalTeams,
      totalMatches: totalMatches,
      totalRounds: totalRounds,
      version: version ?? this.version,
      configuration: configuration,
      createdBy: createdBy,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'tournamentId': tournamentId,
        'format': format.wire,
        'status': status.wire,
        'totalTeams': totalTeams,
        'totalMatches': totalMatches,
        'totalRounds': totalRounds,
        'version': version,
        'configuration': configuration.toJson(),
        'createdBy': createdBy,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory Fixture.fromJson(Object? raw) {
    final json = JsonRead.map(raw, 'fixture');
    final totalTeams = JsonRead.integer(json, 'totalTeams');
    final totalMatches = JsonRead.integer(json, 'totalMatches');
    final totalRounds = JsonRead.integer(json, 'totalRounds');
    final version = JsonRead.integer(json, 'version');
    if (totalTeams < 0 || totalMatches < 0 || totalRounds < 0 || version < 1) {
      throw FixtureParseException('fixture totals/version out of range');
    }
    final configuration = FixtureConfiguration.fromJson(json['configuration']);
    final format = JsonRead.enumValue(json, 'format', FixtureFormat.tryParse);
    if (configuration.format != format) {
      throw FixtureParseException('configuration format does not match');
    }
    return Fixture(
      id: JsonRead.string(json, 'id'),
      tournamentId: JsonRead.string(json, 'tournamentId'),
      format: format,
      status: JsonRead.enumValue(json, 'status', FixtureStatus.tryParse),
      totalTeams: totalTeams,
      totalMatches: totalMatches,
      totalRounds: totalRounds,
      version: version,
      configuration: configuration,
      createdBy: JsonRead.string(json, 'createdBy'),
      createdAt: JsonRead.dateTime(json, 'createdAt'),
      updatedAt: JsonRead.dateTime(json, 'updatedAt'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Fixture &&
      other.id == id &&
      other.tournamentId == tournamentId &&
      other.format == format &&
      other.status == status &&
      other.totalTeams == totalTeams &&
      other.totalMatches == totalMatches &&
      other.totalRounds == totalRounds &&
      other.version == version &&
      other.configuration == configuration &&
      other.createdBy == createdBy &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(
        id,
        tournamentId,
        format,
        status,
        totalTeams,
        totalMatches,
        totalRounds,
        version,
        configuration,
        createdBy,
        createdAt,
        updatedAt,
      );
}

/// A complete fixture: header, teams, groups and rounds (with matches).
/// This is also the payload sent to the server RPCs.
class FixturePlan {
  const FixturePlan({
    required this.fixture,
    required this.teams,
    required this.groups,
    required this.rounds,
  });

  final Fixture fixture;
  final List<FixtureTeam> teams;
  final List<FixtureGroup> groups;
  final List<FixtureRound> rounds;

  Iterable<FixtureMatch> get allMatches sync* {
    for (final round in rounds) {
      yield* round.matches;
    }
  }

  FixturePlan copyWithFixture(Fixture fixture) => FixturePlan(
        fixture: fixture,
        teams: teams,
        groups: groups,
        rounds: rounds,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'fixture': fixture.toJson(),
        'teams': teams.map((t) => t.toJson()).toList(),
        'groups': groups.map((g) => g.toJson()).toList(),
        'rounds': rounds.map((r) => r.toJson()).toList(),
      };

  factory FixturePlan.fromJson(Object? raw) {
    final json = JsonRead.map(raw, 'fixture plan');
    return FixturePlan(
      fixture: Fixture.fromJson(json['fixture']),
      teams: JsonRead.list(json, 'teams')
          .map(FixtureTeam.fromJson)
          .toList(growable: false),
      groups: JsonRead.list(json, 'groups')
          .map(FixtureGroup.fromJson)
          .toList(growable: false),
      rounds: JsonRead.list(json, 'rounds')
          .map(FixtureRound.fromJson)
          .toList(growable: false),
    );
  }

  /// Returns null for damaged data instead of throwing.
  static FixturePlan? tryFromJson(Object? raw) =>
      JsonRead.guard(() => FixturePlan.fromJson(raw));

  @override
  bool operator ==(Object other) =>
      other is FixturePlan &&
      other.fixture == fixture &&
      listEquals(other.teams, teams) &&
      listEquals(other.groups, groups) &&
      listEquals(other.rounds, rounds);

  @override
  int get hashCode => Object.hash(
        fixture,
        Object.hashAll(teams),
        Object.hashAll(groups),
        Object.hashAll(rounds),
      );
}
