import 'dart:typed_data';

import '../location/area_location.dart';
import 'registration_models.dart';
import 'team_models.dart';

String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;

DateTime? _time(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toUtc() : null;

/// One line of the registration history.
class RegistrationEvent {
  const RegistrationEvent({
    required this.id,
    required this.registrationId,
    required this.event,
    required this.createdAt,
    this.byUserId,
    this.byName,
    this.reason,
  });

  final String id;
  final String registrationId;

  /// submitted, approved, rejected, waitlisted, withdrawn, players_changed,
  /// team_changed.
  final String event;
  final String? byUserId;
  final String? byName;
  final String? reason;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'registration_id': registrationId,
        'event': event,
        'by_user': byUserId,
        'by_name': byName,
        'reason': reason,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  static RegistrationEvent? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = _str(json['id']);
    final rid = _str(json['registration_id']);
    final event = _str(json['event']);
    final at = _time(json['created_at']);
    if (id == null || rid == null || event == null || at == null) return null;
    return RegistrationEvent(
      id: id,
      registrationId: rid,
      event: event,
      byUserId: _str(json['by_user']),
      byName: _str(json['by_name']),
      reason: _str(json['reason']),
      createdAt: at,
    );
  }
}

/// A player as the public may see it.
class PublicPlayer {
  const PublicPlayer({
    required this.id,
    required this.fullName,
    required this.jerseyNumber,
    required this.position,
    required this.isCaptain,
    this.photoPath,
  });

  final String id;
  final String fullName;
  final int jerseyNumber;
  final String position;
  final bool isCaptain;

  /// Null unless the team allowed player photos.
  final String? photoPath;
}

/// A team as the public may see it. No phone number, no applicant id.
class PublicTeamView {
  const PublicTeamView({
    required this.teamId,
    required this.name,
    required this.players,
    this.registrationId,
    this.tournamentId,
    this.logoPath,
    this.area,
    this.description,
    this.captainName,
  });

  final String teamId;
  final String? registrationId;
  final String? tournamentId;
  final String name;
  final String? logoPath;
  final AreaLocation? area;
  final String? description;
  final String? captainName;
  final List<PublicPlayer> players;

  int get playerCount => players.length;
}

/// Everything needed to submit a registration.
class SubmitRequest {
  const SubmitRequest({
    required this.registrationId,
    required this.tournamentId,
    required this.team,
    required this.players,
    this.showPlayerPhotos = false,
    this.images = const TeamImages.none(),
  });

  final String registrationId;
  final String tournamentId;
  final Team team;
  final List<TeamPlayer> players;
  final bool showPlayerPhotos;
  final TeamImages images;
}

class SubmitResult {
  const SubmitResult({required this.registration, required this.queued});

  final Registration registration;

  /// True when the request waits in the outbox.
  final bool queued;
}

/// Bytes helper for tests and widgets.
typedef ImageBytes = Uint8List;
