import '../security/input_validators.dart';
import '../tournament/tournament_status.dart';
import 'registration_models.dart';
import 'team_models.dart';

/// A rule that a value breaks. The screens turn it into a message.
enum RuleIssue {
  teamName,
  description,
  logo,
  phone,
  playerName,
  jerseyRange,
  jerseyTaken,
  position,
  noCaptain,
  manyCaptains,
  tooFew,
  tooMany,
  hardLimit,
}

enum RegistrationErrorKind {
  notSignedIn,
  notAllowed,
  invalid,
  closed,
  tournamentUnavailable,
  duplicateName,
  alreadyRegistered,
  tooManyTeams,
  tooManyRegistrations,
  notFound,
  illegalStep,
  reasonRequired,
  noFreePlace,
  editLocked,
  rateLimited,
  teamInUse,
}

/// Thrown by the repositories when a rule is broken.
class RegistrationException implements Exception {
  const RegistrationException(this.kind, {this.issue});

  final RegistrationErrorKind kind;
  final RuleIssue? issue;

  @override
  String toString() => 'RegistrationException(${kind.name}, ${issue?.name})';
}

/// Counts of registrations by status.
class RegistrationCounts {
  const RegistrationCounts({
    this.pending = 0,
    this.approved = 0,
    this.waitlisted = 0,
    this.rejected = 0,
    this.withdrawn = 0,
  });

  final int pending;
  final int approved;
  final int waitlisted;
  final int rejected;
  final int withdrawn;
}

/// All registration rules in one place (mirrored in SQL).
class RegistrationRules {
  const RegistrationRules._();

  static const int maxTeamsPerOwner = 5;
  static const int maxActiveRegistrations = 10;
  static const int hardMaxPlayers = 25;
  static const int maxPhotosPerRegistration = 15;
  static const int nameMin = 3;
  static const int nameMax = 40;
  static const int descriptionMax = 200;
  static const int reasonMin = 10;
  static const int reasonMax = 300;
  static const int maxLogoBytes = 600 * 1024;
  static const int maxPlayerPhotoBytes = 100 * 1024;

  static final RegExp _spaces = RegExp(r'\s+');
  static final RegExp _letter = RegExp(r'\p{L}', unicode: true);

  /// Sanitised text with single spaces.
  static String clean(String? text, {int maxLength = 300}) {
    final safe = InputValidators.sanitizeText(text ?? '', maxLength: maxLength);
    return safe.replaceAll(_spaces, ' ').trim();
  }

  static int _len(String s) => s.runes.length;

  /// Key for duplicate checks: trimmed, single spaces, lower case.
  static String nameKey(String? name) => clean(name, maxLength: 200).toLowerCase();

  static RuleIssue? validateTeamName(String? raw) {
    final n = clean(raw, maxLength: 200);
    if (_len(n) < nameMin || _len(n) > nameMax || !_letter.hasMatch(n)) {
      return RuleIssue.teamName;
    }
    return null;
  }

  static RuleIssue? validateDescription(String? raw) =>
      _len(clean(raw, maxLength: 1000)) > descriptionMax
          ? RuleIssue.description
          : null;

  static RuleIssue? validatePhone(String? raw) =>
      raw != null && InputValidators.normalizeBdPhone(raw) != null
          ? null
          : RuleIssue.phone;

  /// Jersey number from text (Bangla digits accepted). Null if not 0 to 99.
  static int? parseJersey(String? raw) {
    if (raw == null) return null;
    final n = int.tryParse(InputValidators.toAsciiDigits(raw.trim()));
    return n != null && n >= 0 && n <= 99 ? n : null;
  }

  static RuleIssue? validatePlayer(TeamPlayer p, TeamSport sport) {
    if (InputValidators.validatePersonName(p.fullName) != null) {
      return RuleIssue.playerName;
    }
    if (p.jerseyNumber < 0 || p.jerseyNumber > 99) return RuleIssue.jerseyRange;
    if (!Positions.isValid(sport, p.position)) return RuleIssue.position;
    return null;
  }

  /// All problems of a player list. [min] and [max] come from the tournament.
  static List<RuleIssue> validatePlayers(
    List<TeamPlayer> players,
    TeamSport sport, {
    int min = 0,
    int max = hardMaxPlayers,
  }) {
    final issues = <RuleIssue>[];
    void add(RuleIssue i) {
      if (!issues.contains(i)) issues.add(i);
    }

    for (final p in players) {
      final i = validatePlayer(p, sport);
      if (i != null) add(i);
    }
    final seen = <int>{};
    for (final p in players) {
      if (!seen.add(p.jerseyNumber)) add(RuleIssue.jerseyTaken);
    }
    final captains = players.where((p) => p.isCaptain).length;
    if (captains == 0 && (players.isNotEmpty || min > 0)) add(RuleIssue.noCaptain);
    if (captains > 1) add(RuleIssue.manyCaptains);
    final limit = max < hardMaxPlayers ? max : hardMaxPlayers;
    if (players.length > hardMaxPlayers) {
      add(RuleIssue.hardLimit);
    } else if (players.length > limit) {
      add(RuleIssue.tooMany);
    }
    if (players.length < min) add(RuleIssue.tooFew);
    return issues;
  }

  /// Problems of the team step of the wizard.
  static List<RuleIssue> validateTeamStep({
    required String name,
    required String? description,
    required String? phone,
    required bool hasLogo,
  }) =>
      [
        if (validateTeamName(name) != null) RuleIssue.teamName,
        if (validateDescription(description) != null) RuleIssue.description,
        if (validatePhone(phone) != null) RuleIssue.phone,
        if (!hasLogo) RuleIssue.logo,
      ];

  static String captainName(List<TeamPlayer> players) {
    for (final p in players) {
      if (p.isCaptain) return clean(p.fullName, maxLength: 60);
    }
    return '';
  }

  // ---- reasons -----------------------------------------------------------

  static String cleanReason(String? text) =>
      clean(text, maxLength: reasonMax);

  static bool isValidReason(String? text) =>
      _len(cleanReason(text)) >= reasonMin;

  // ---- tournament side ---------------------------------------------------

  static bool isOpen(RegistrationTournamentInfo info, DateTime now) {
    if (info.status != TournamentStatus.registrationOpen) return false;
    final deadline = info.registrationDeadline;
    return deadline == null || now.isBefore(deadline);
  }

  static bool hasFreePlace(int approved, int? teamLimit) =>
      teamLimit == null || approved < teamLimit;

  /// New registrations wait in the list when every place is taken.
  static RegistrationStatus initialStatus({
    required int approvedCount,
    required int? teamLimit,
  }) =>
      hasFreePlace(approvedCount, teamLimit)
          ? RegistrationStatus.pending
          : RegistrationStatus.waitlisted;

  // ---- status moves --------------------------------------------------------

  static List<RegistrationDecision> nextAllowedDecisions(
    RegistrationStatus from,
  ) =>
      switch (from) {
        RegistrationStatus.pending => const [
            RegistrationDecision.approve,
            RegistrationDecision.reject,
            RegistrationDecision.waitlist,
          ],
        RegistrationStatus.waitlisted => const [
            RegistrationDecision.approve,
            RegistrationDecision.reject,
          ],
        RegistrationStatus.approved => const [RegistrationDecision.reject],
        _ => const <RegistrationDecision>[],
      };

  static RegistrationStatus? applyDecision(
    RegistrationStatus from,
    RegistrationDecision d,
  ) {
    if (!nextAllowedDecisions(from).contains(d)) return null;
    return switch (d) {
      RegistrationDecision.approve => RegistrationStatus.approved,
      RegistrationDecision.reject => RegistrationStatus.rejected,
      RegistrationDecision.waitlist => RegistrationStatus.waitlisted,
    };
  }

  static bool requiresReason(RegistrationDecision d) =>
      d == RegistrationDecision.reject;

  static bool canWithdraw(RegistrationStatus s) => s.isActive;

  /// One place for the "can the team change its players" rule.
  /// Step 1B.8 (squad lock) will extend this function.
  static bool canEditPlayers({
    required TournamentStatus tournament,
    required RegistrationStatus registration,
  }) {
    if (!registration.isActive) return false;
    return tournament != TournamentStatus.ongoing &&
        tournament != TournamentStatus.completed &&
        tournament != TournamentStatus.cancelled;
  }

  static RegistrationCounts counts(Iterable<Registration> list) {
    var p = 0, a = 0, w = 0, r = 0, x = 0;
    for (final reg in list) {
      switch (reg.status) {
        case RegistrationStatus.pending:
          p++;
        case RegistrationStatus.approved:
          a++;
        case RegistrationStatus.waitlisted:
          w++;
        case RegistrationStatus.rejected:
          r++;
        case RegistrationStatus.withdrawn:
          x++;
      }
    }
    return RegistrationCounts(
      pending: p,
      approved: a,
      waitlisted: w,
      rejected: r,
      withdrawn: x,
    );
  }

  // ---- privacy ---------------------------------------------------------------

  /// The public form of a registration. No phone, no applicant id. Player
  /// photos only when the team allowed them.
  static PublicTeamView toPublic(Registration r) => PublicTeamView(
        teamId: r.teamId,
        registrationId: r.id,
        tournamentId: r.tournamentId,
        name: r.teamName,
        logoPath: r.logoPath,
        area: r.area,
        description: r.description,
        captainName: r.captainName.isEmpty ? null : r.captainName,
        players: [
          for (final p in r.players)
            PublicPlayer(
              id: p.id,
              fullName: p.fullName,
              jerseyNumber: p.jerseyNumber,
              position: p.position,
              isCaptain: p.isCaptain,
              photoPath: r.showPlayerPhotos ? p.photoPath : null,
            ),
        ],
      );
}
