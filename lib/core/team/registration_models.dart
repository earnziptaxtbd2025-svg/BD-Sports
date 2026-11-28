import 'dart:convert';
import '../location/area_location.dart';
import '../tournament/tournament_status.dart';
import 'team_models.dart';

const Object _keep = Object();

String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;

DateTime? _time(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toUtc() : null;

enum RegistrationStatus {
  pending('pending'),
  approved('approved'),
  rejected('rejected'),
  waitlisted('waitlisted'),
  withdrawn('withdrawn');

  const RegistrationStatus(this.code);

  final String code;

  static RegistrationStatus? tryFromCode(String? code) {
    for (final s in RegistrationStatus.values) {
      if (s.code == code) return s;
    }
    return null;
  }

  /// Counts for the limits: pending, waitlisted and approved.
  bool get isActive =>
      this == pending || this == waitlisted || this == approved;

  bool get isFinal => this == rejected || this == withdrawn;
}

/// Local only. notAccepted carries the server's reason.
enum RegistrationSyncState {
  synced('synced'),
  sending('sending'),
  notAccepted('not_accepted');

  const RegistrationSyncState(this.code);

  final String code;

  static RegistrationSyncState tryFromCode(String? code) {
    for (final s in RegistrationSyncState.values) {
      if (s.code == code) return s;
    }
    return RegistrationSyncState.synced;
  }
}

/// Organizer decisions (the codes are the SQL values).
enum RegistrationDecision {
  approve('approve'),
  reject('reject'),
  waitlist('waitlist');

  const RegistrationDecision(this.code);

  final String code;
}

/// What the wizard needs to know about the tournament.
class RegistrationTournamentInfo {
  const RegistrationTournamentInfo({
    required this.id,
    required this.title,
    required this.sport,
    required this.status,
    this.startDate,
    this.endDate,
    this.feeTaka = 0,
    this.teamLimit,
    this.minPlayers,
    this.maxPlayers,
    this.registrationDeadline,
    this.areaSummary,
  });

  final String id;
  final String title;
  final TeamSport sport;
  final DateTime? startDate;
  final DateTime? endDate;
  final int feeTaka;
  final int? teamLimit;
  final int? minPlayers;
  final int? maxPlayers;
  final DateTime? registrationDeadline;
  final TournamentStatus status;
  final String? areaSummary;

  int get minPlayersOrDefault => minPlayers ?? 1;

  int get maxPlayersOrDefault => maxPlayers ?? 25;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'sport': sport.code,
        'start_date': startDate?.toUtc().toIso8601String(),
        'end_date': endDate?.toUtc().toIso8601String(),
        'fee_taka': feeTaka,
        'team_limit': teamLimit,
        'min_players': minPlayers,
        'max_players': maxPlayers,
        'registration_deadline':
            registrationDeadline?.toUtc().toIso8601String(),
        'status': status.code,
        'area_summary': areaSummary,
      };

  static RegistrationTournamentInfo? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = _str(json['id']);
    final sport = TeamSport.tryFromCode(_str(json['sport']));
    final status = TournamentStatus.tryFromCode(_str(json['status']));
    if (id == null || sport == null || status == null) return null;
    int? asInt(Object? v) => v is num ? v.toInt() : null;
    return RegistrationTournamentInfo(
      id: id,
      title: _str(json['title']) ?? '',
      sport: sport,
      status: status,
      startDate: _time(json['start_date']),
      endDate: _time(json['end_date']),
      feeTaka: asInt(json['fee_taka']) ?? 0,
      teamLimit: asInt(json['team_limit']),
      minPlayers: asInt(json['min_players']),
      maxPlayers: asInt(json['max_players']),
      registrationDeadline: _time(json['registration_deadline']),
      areaSummary: _str(json['area_summary']),
    );
  }
}

/// One team in one tournament (a snapshot of the team and its players).
class Registration {
  const Registration({
    required this.id,
    required this.tournamentId,
    required this.teamId,
    required this.applicantId,
    required this.teamName,
    required this.captainName,
    required this.players,
    required this.status,
    required this.createdAt,
    this.logoPath,
    this.area,
    this.contactPhone,
    this.description,
    this.showPlayerPhotos = false,
    this.rejectionReason,
    this.syncState = RegistrationSyncState.synced,
    this.syncReason,
    this.decidedAt,
  });

  final String id;
  final String tournamentId;
  final String teamId;
  final String applicantId;
  final String teamName;
  final String? logoPath;
  final AreaLocation? area;
  final String? contactPhone;
  final String? description;
  final String captainName;
  final List<TeamPlayer> players;
  final bool showPlayerPhotos;
  final RegistrationStatus status;
  final String? rejectionReason;
  final RegistrationSyncState syncState;

  /// The server's reason when syncState is notAccepted.
  final String? syncReason;
  final DateTime createdAt;
  final DateTime? decidedAt;

  Registration copyWith({
    String? teamName,
    Object? logoPath = _keep,
    Object? area = _keep,
    Object? contactPhone = _keep,
    Object? description = _keep,
    String? captainName,
    List<TeamPlayer>? players,
    bool? showPlayerPhotos,
    RegistrationStatus? status,
    Object? rejectionReason = _keep,
    RegistrationSyncState? syncState,
    Object? syncReason = _keep,
    Object? decidedAt = _keep,
  }) =>
      Registration(
        id: id,
        tournamentId: tournamentId,
        teamId: teamId,
        applicantId: applicantId,
        teamName: teamName ?? this.teamName,
        logoPath:
            identical(logoPath, _keep) ? this.logoPath : logoPath as String?,
        area: identical(area, _keep) ? this.area : area as AreaLocation?,
        contactPhone: identical(contactPhone, _keep)
            ? this.contactPhone
            : contactPhone as String?,
        description: identical(description, _keep)
            ? this.description
            : description as String?,
        captainName: captainName ?? this.captainName,
        players: players ?? this.players,
        showPlayerPhotos: showPlayerPhotos ?? this.showPlayerPhotos,
        status: status ?? this.status,
        rejectionReason: identical(rejectionReason, _keep)
            ? this.rejectionReason
            : rejectionReason as String?,
        syncState: syncState ?? this.syncState,
        syncReason: identical(syncReason, _keep)
            ? this.syncReason
            : syncReason as String?,
        createdAt: createdAt,
        decidedAt: identical(decidedAt, _keep)
            ? this.decidedAt
            : decidedAt as DateTime?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'tournament_id': tournamentId,
        'team_id': teamId,
        'applicant_id': applicantId,
        'team_name': teamName,
        'logo_path': logoPath,
        'area': area?.toJson(),
        'contact_phone': contactPhone,
        'description': description,
        'captain_name': captainName,
        'players': [for (final p in players) p.toJson()],
        'show_player_photos': showPlayerPhotos,
        'status': status.code,
        'rejection_reason': rejectionReason,
        'sync_state': syncState.code,
        'sync_reason': syncReason,
        'created_at': createdAt.toUtc().toIso8601String(),
        'decided_at': decidedAt?.toUtc().toIso8601String(),
      };

  /// Reads a local JSON map or a server row (with registration_players).
  static Registration? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = _str(json['id']);
    final tid = _str(json['tournament_id']);
    final teamId = _str(json['team_id']);
    final applicant = _str(json['applicant_id']);
    final name = _str(json['team_name']);
    final status = RegistrationStatus.tryFromCode(_str(json['status']));
    final created = _time(json['created_at']);
    final raw = json['players'] ?? json['registration_players'];
    if (id == null ||
        tid == null ||
        teamId == null ||
        applicant == null ||
        name == null ||
        status == null ||
        created == null ||
        raw is! List) {
      return null;
    }
    final players = [
      for (final p in raw)
        if (TeamPlayer.fromJson(p) != null) TeamPlayer.fromJson(p)!,
    ]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return Registration(
      id: id,
      tournamentId: tid,
      teamId: teamId,
      applicantId: applicant,
      teamName: name,
      logoPath: _str(json['logo_path']),
      area: AreaLocation.fromJson(json['area']),
      contactPhone: _str(json['contact_phone']),
      description: _str(json['description']),
      captainName: _str(json['captain_name']) ?? '',
      players: players,
      showPlayerPhotos: json['show_player_photos'] == true,
      status: status,
      rejectionReason: _str(json['rejection_reason']),
      syncState: RegistrationSyncState.tryFromCode(_str(json['sync_state'])),
      syncReason: _str(json['sync_reason']),
      createdAt: created,
      decidedAt: _time(json['decided_at']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Registration &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

export 'registration_public_models.dart';
