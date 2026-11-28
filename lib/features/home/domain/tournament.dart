import 'sport.dart';

/// Lifecycle status of a tournament as reported by the backend.
///
/// Only [upcoming] and [ongoing] are discoverable on the Home Page. Drafts,
/// pending-approval, completed and cancelled tournaments never appear, and
/// [unknown] (an unmapped backend value) is treated as hidden, fail-closed.
enum TournamentStatus {
  draft,
  pendingApproval,
  upcoming,
  ongoing,
  completed,
  cancelled,
  unknown;

  bool get isHomeVisible =>
      this == TournamentStatus.upcoming || this == TournamentStatus.ongoing;
}

enum RegistrationStatus { open, closed, notStarted, unknown }

/// Public-facing tournament data used by the Home Page.
///
/// The repository adapter is responsible for mapping the real backend record
/// into this class and for never including private organizer information.
class Tournament {
  const Tournament({
    required this.id,
    required this.name,
    required this.sport,
    required this.status,
    this.registration = RegistrationStatus.unknown,
    this.startDate,
    this.createdAt,
    this.posterUrl,
    this.locationLabel,
    this.organizerName,
    this.prizeText,
    this.registeredTeams,
    this.isFeatured = false,
  });

  final String id;
  final String name;
  final Sport sport;
  final TournamentStatus status;
  final RegistrationStatus registration;

  /// Instants should be UTC. Display converts to Bangladesh time.
  final DateTime? startDate;
  final DateTime? createdAt;

  final String? posterUrl;
  final String? locationLabel;
  final String? organizerName;
  final String? prizeText;

  /// Real registered-team count, only when the backend provides it.
  final int? registeredTeams;

  /// Must come from a trusted backend field / approved configuration.
  final bool isFeatured;
}
