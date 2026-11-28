/// Life cycle of a tournament.
enum TournamentStatus {
  draft('draft'),
  pendingApproval('pending_approval'),
  published('published'),
  registrationOpen('registration_open'),
  registrationClosed('registration_closed'),
  ongoing('ongoing'),
  completed('completed'),
  cancelled('cancelled');

  const TournamentStatus(this.code);

  /// Value stored in the database.
  final String code;

  /// Unknown or null gives null, never a guess.
  static TournamentStatus? tryFromCode(String? code) {
    if (code == null) return null;
    for (final status in TournamentStatus.values) {
      if (status.code == code) return status;
    }
    return null;
  }

  /// No change leaves a final status.
  bool get isFinal =>
      this == TournamentStatus.completed || this == TournamentStatus.cancelled;

  /// Visible to everybody (published through cancelled).
  bool get isPublic => index >= TournamentStatus.published.index;

  /// Position on the timeline. Cancelled is not on it.
  int get timelineIndex => switch (this) {
        TournamentStatus.draft => 0,
        TournamentStatus.pendingApproval => 1,
        TournamentStatus.published => 2,
        TournamentStatus.registrationOpen => 3,
        TournamentStatus.registrationClosed => 3,
        TournamentStatus.ongoing => 4,
        TournamentStatus.completed => 5,
        TournamentStatus.cancelled => -1,
      };
}
