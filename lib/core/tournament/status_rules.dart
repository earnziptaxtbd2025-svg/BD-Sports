import '../auth/access_policy.dart';
import '../auth/app_user.dart';
import 'tournament_status.dart';
import '../auth/permission.dart';

/// Who is acting on the status.
enum StatusActor { organizer, admin }

/// Names of the buttons.
enum StatusActionKind {
  submit,
  withdraw,
  approve,
  reject,
  openRegistration,
  closeRegistration,
  reopenRegistration,
  start,
  complete,
  cancel,
}

/// Fields of a tournament that can be locked by status.
enum TournamentField {
  name,
  sport,
  format,
  description,
  images,
  contacts,
  prizes,
  dates,
  location,
  fee,
  ageLimit,
  registrationDeadline,
  teamLimit,
}

/// One legal change of status for one kind of actor.
class StatusTransition {
  const StatusTransition(
    this.from,
    this.to,
    this.kind,
    this.actor, {
    this.requiresReason = false,
    this.isForward = false,
  });

  final TournamentStatus from;
  final TournamentStatus to;
  final StatusActionKind kind;
  final StatusActor actor;
  final bool requiresReason;
  final bool isForward;
}

/// All status rules. Pure Dart.
class StatusRules {
  const StatusRules._();

  static const int reasonMinLength = 10;
  static const int reasonMaxLength = 300;

  /// The only legal changes, in the order buttons should appear.
  static const List<StatusTransition> transitions = [
    // draft
    StatusTransition(
      TournamentStatus.draft,
      TournamentStatus.pendingApproval,
      StatusActionKind.submit,
      StatusActor.organizer,
      isForward: true,
    ),
    StatusTransition(
      TournamentStatus.draft,
      TournamentStatus.cancelled,
      StatusActionKind.cancel,
      StatusActor.organizer,
      requiresReason: true,
    ),
    StatusTransition(
      TournamentStatus.draft,
      TournamentStatus.cancelled,
      StatusActionKind.cancel,
      StatusActor.admin,
      requiresReason: true,
    ),
    // pending approval
    StatusTransition(
      TournamentStatus.pendingApproval,
      TournamentStatus.published,
      StatusActionKind.approve,
      StatusActor.admin,
      isForward: true,
    ),
    StatusTransition(
      TournamentStatus.pendingApproval,
      TournamentStatus.draft,
      StatusActionKind.withdraw,
      StatusActor.organizer,
    ),
    StatusTransition(
      TournamentStatus.pendingApproval,
      TournamentStatus.draft,
      StatusActionKind.reject,
      StatusActor.admin,
      requiresReason: true,
    ),
    StatusTransition(
      TournamentStatus.pendingApproval,
      TournamentStatus.cancelled,
      StatusActionKind.cancel,
      StatusActor.organizer,
      requiresReason: true,
    ),
    StatusTransition(
      TournamentStatus.pendingApproval,
      TournamentStatus.cancelled,
      StatusActionKind.cancel,
      StatusActor.admin,
      requiresReason: true,
    ),
    // published
    StatusTransition(
      TournamentStatus.published,
      TournamentStatus.registrationOpen,
      StatusActionKind.openRegistration,
      StatusActor.organizer,
      isForward: true,
    ),
    StatusTransition(
      TournamentStatus.published,
      TournamentStatus.cancelled,
      StatusActionKind.cancel,
      StatusActor.organizer,
      requiresReason: true,
    ),
    StatusTransition(
      TournamentStatus.published,
      TournamentStatus.cancelled,
      StatusActionKind.cancel,
      StatusActor.admin,
      requiresReason: true,
    ),
    // registration open
    StatusTransition(
      TournamentStatus.registrationOpen,
      TournamentStatus.registrationClosed,
      StatusActionKind.closeRegistration,
      StatusActor.organizer,
      isForward: true,
    ),
    StatusTransition(
      TournamentStatus.registrationOpen,
      TournamentStatus.cancelled,
      StatusActionKind.cancel,
      StatusActor.organizer,
      requiresReason: true,
    ),
    StatusTransition(
      TournamentStatus.registrationOpen,
      TournamentStatus.cancelled,
      StatusActionKind.cancel,
      StatusActor.admin,
      requiresReason: true,
    ),
    // registration closed
    StatusTransition(
      TournamentStatus.registrationClosed,
      TournamentStatus.ongoing,
      StatusActionKind.start,
      StatusActor.organizer,
      isForward: true,
    ),
    StatusTransition(
      TournamentStatus.registrationClosed,
      TournamentStatus.registrationOpen,
      StatusActionKind.reopenRegistration,
      StatusActor.organizer,
    ),
    StatusTransition(
      TournamentStatus.registrationClosed,
      TournamentStatus.cancelled,
      StatusActionKind.cancel,
      StatusActor.organizer,
      requiresReason: true,
    ),
    StatusTransition(
      TournamentStatus.registrationClosed,
      TournamentStatus.cancelled,
      StatusActionKind.cancel,
      StatusActor.admin,
      requiresReason: true,
    ),
    // ongoing
    StatusTransition(
      TournamentStatus.ongoing,
      TournamentStatus.completed,
      StatusActionKind.complete,
      StatusActor.organizer,
      isForward: true,
    ),
    StatusTransition(
      TournamentStatus.ongoing,
      TournamentStatus.cancelled,
      StatusActionKind.cancel,
      StatusActor.organizer,
      requiresReason: true,
    ),
    StatusTransition(
      TournamentStatus.ongoing,
      TournamentStatus.cancelled,
      StatusActionKind.cancel,
      StatusActor.admin,
      requiresReason: true,
    ),
  ];

  /// Actors of this user for this tournament. Suspended or null: none.
  ///
  /// [organizerId] is the person who made the tournament: that person is its
  /// organizer even before any tournament role is stored for them.
  static Set<StatusActor> actorsFor(
    AppUser? user,
    String tournamentId, {
    String? organizerId,
  }) {
    if (user == null || user.isSuspended) return <StatusActor>{};
    return {
      if (organizerId == user.id ||
          AccessPolicy.can(
            user,
            Permission.editTournament,
            tournamentId: tournamentId,
          ))
        StatusActor.organizer,
      if (AccessPolicy.can(user, Permission.approveTournament))
        StatusActor.admin,
    };
  }

  /// Buttons for this status: forward, then back or reopen, cancel last.
  static List<StatusTransition> allowedFrom(
    TournamentStatus from,
    Set<StatusActor> actors,
  ) {
    final seen = <StatusActionKind>{};
    final result = <StatusTransition>[];
    for (final t in transitions) {
      if (t.from != from || !actors.contains(t.actor)) continue;
      if (seen.add(t.kind)) result.add(t);
    }
    return result;
  }

  /// True when the pair exists in the table, whoever the actor is.
  static bool isLegalPair(TournamentStatus from, TournamentStatus to) =>
      transitions.any((t) => t.from == from && t.to == to);

  /// Transitions of this pair that the actors may use.
  static List<StatusTransition> permitted(
    TournamentStatus from,
    TournamentStatus to,
    Set<StatusActor> actors,
  ) =>
      transitions
          .where((t) => t.from == from && t.to == to && actors.contains(t.actor))
          .toList();

  static bool canTransition(
    TournamentStatus from,
    TournamentStatus to,
    Set<StatusActor> actors,
  ) =>
      permitted(from, to, actors).isNotEmpty;

  /// A reason is needed only when every permitted way needs one.
  static bool reasonRequiredFor(
    TournamentStatus from,
    TournamentStatus to,
    Set<StatusActor> actors,
  ) {
    final list = permitted(from, to, actors);
    return list.isNotEmpty && list.every((t) => t.requiresReason);
  }

  static final RegExp _controlChars = RegExp(r'[\u0000-\u001F\u007F]');
  static final RegExp _spaces = RegExp(r'\s+');

  /// Sanitised reason: no control characters, single spaces, max 300.
  static String cleanReason(String? text) {
    if (text == null) return '';
    final spaced =
        text.replaceAll(_controlChars, ' ').replaceAll(_spaces, ' ').trim();
    final runes = spaced.runes.toList();
    if (runes.length <= reasonMaxLength) return spaced;
    return String.fromCharCodes(runes.take(reasonMaxLength)).trim();
  }

  static bool isValidReason(String? text) =>
      cleanReason(text).runes.length >= reasonMinLength;

  static const Set<TournamentField> _openFields = {
    TournamentField.description,
    TournamentField.images,
    TournamentField.contacts,
    TournamentField.prizes,
    TournamentField.registrationDeadline,
    TournamentField.teamLimit,
  };

  /// Field locking by status.
  static bool canEdit(TournamentStatus status, TournamentField field) =>
      switch (status) {
        TournamentStatus.draft => true,
        TournamentStatus.pendingApproval => false,
        TournamentStatus.published =>
          field != TournamentField.sport && field != TournamentField.format,
        TournamentStatus.registrationOpen => _openFields.contains(field),
        TournamentStatus.registrationClosed ||
        TournamentStatus.ongoing =>
          field == TournamentField.contacts || field == TournamentField.images,
        TournamentStatus.completed || TournamentStatus.cancelled => false,
      };

  /// The team limit may only grow, and never below the registered teams.
  static bool canChangeTeamLimit({
    required TournamentStatus status,
    required int current,
    required int next,
    required int registeredTeams,
  }) =>
      canEdit(status, TournamentField.teamLimit) &&
      next >= current &&
      next >= registeredTeams;

  /// Display only. The server makes the real automatic changes.
  static TournamentStatus effectiveStatus({
    required TournamentStatus status,
    required DateTime now,
    DateTime? registrationOpensAt,
    DateTime? registrationDeadline,
    int? registeredTeams,
    int? teamLimit,
  }) {
    if (status == TournamentStatus.published &&
        registrationOpensAt != null &&
        !now.isBefore(registrationOpensAt)) {
      return TournamentStatus.registrationOpen;
    }
    if (status == TournamentStatus.registrationOpen) {
      final pastDeadline =
          registrationDeadline != null && !now.isBefore(registrationDeadline);
      final full = teamLimit != null &&
          registeredTeams != null &&
          registeredTeams >= teamLimit;
      if (pastDeadline || full) return TournamentStatus.registrationClosed;
    }
    return status;
  }
}
