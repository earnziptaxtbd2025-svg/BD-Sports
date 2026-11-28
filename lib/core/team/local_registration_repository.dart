import 'local_public_ops.dart';
import 'local_registration_base.dart';
import 'local_team_ops.dart';
import 'registration_models.dart';
import 'registration_repository.dart';
import 'registration_rules.dart';
import 'team_models.dart';

/// Applies all rules on the phone. It is the whole backend in preview mode
/// and the local copy (cache) when a backend is configured.
class LocalRegistrationRepository extends LocalRegistrationBase
    with LocalTeamOps, LocalPublicOps
    implements RegistrationRepository {
  LocalRegistrationRepository({
    required super.store,
    required super.currentUser,
    required super.info,
    super.now,
    super.markSending,
    super.seedDemo,
    super.devManager,
    super.saveLimiter,
    super.submitLimiter,
  });

  // ---- registrations -----------------------------------------------------

  @override
  Future<List<Registration>> myRegistrations() async {
    final id = user().id;
    return regs().where((r) => r.applicantId == id).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<List<Registration>> registrationsFor(String tournamentId) async {
    final user = this.user();
    if (!canManage(user, tournamentId)) throw regError(RegistrationErrorKind.notAllowed);
    await seed(tournamentId);
    return regs().where((r) => r.tournamentId == tournamentId).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  @override
  Future<SubmitResult> submit(SubmitRequest r) async {
    final user = this.user();
    final existing = registrationById(r.registrationId);
    if (existing != null) return SubmitResult(registration: existing, queued: false);
    final t = await info.load(r.tournamentId);
    if (t == null) throw regError(RegistrationErrorKind.tournamentUnavailable);
    if (!RegistrationRules.isOpen(t, clock())) throw regError(RegistrationErrorKind.closed);
    final team = r.team;
    if (team.ownerId != user.id) throw regError(RegistrationErrorKind.notAllowed);
    if (team.sport != t.sport) throw regError(RegistrationErrorKind.invalid);
    final issues = <RuleIssue>[
      ...RegistrationRules.validateTeamStep(
        name: team.name,
        description: team.description,
        phone: team.contactPhone,
        hasLogo: r.images.logo != null || team.logoPath != null,
      ),
      ...RegistrationRules.validatePlayers(
        r.players,
        t.sport,
        min: t.minPlayersOrDefault,
        max: t.maxPlayersOrDefault,
      ),
    ];
    if (issues.isNotEmpty) throw regError(RegistrationErrorKind.invalid, issues.first);
    final photos = r.players
        .where((p) => p.photoPath != null || r.images.playerPhotos.containsKey(p.id))
        .length;
    if (photos > RegistrationRules.maxPhotosPerRegistration) {
      throw regError(RegistrationErrorKind.invalid);
    }
    await seed(r.tournamentId);
    final all = regs();
    final active = all
        .where((e) => e.tournamentId == r.tournamentId && e.status.isActive)
        .toList();
    if (active.any((e) => e.teamId == team.id)) {
      throw regError(RegistrationErrorKind.alreadyRegistered);
    }
    final key = RegistrationRules.nameKey(team.name);
    if (active.any((e) => RegistrationRules.nameKey(e.teamName) == key)) {
      throw regError(RegistrationErrorKind.duplicateName);
    }
    final mine = all.where((e) => e.applicantId == user.id && e.status.isActive);
    if (mine.length >= RegistrationRules.maxActiveRegistrations) {
      throw regError(RegistrationErrorKind.tooManyRegistrations);
    }
    if (!submitLimiter.tryAcquire()) throw regError(RegistrationErrorKind.rateLimited);

    final bundle = await saveTeam(team, r.players, images: r.images);
    final status = RegistrationRules.initialStatus(
      approvedCount: active.where((e) => e.status == RegistrationStatus.approved).length,
      teamLimit: t.teamLimit,
    );
    final reg = Registration(
      id: r.registrationId,
      tournamentId: r.tournamentId,
      teamId: team.id,
      applicantId: user.id,
      teamName: bundle.team.name,
      logoPath: bundle.team.logoPath,
      area: bundle.team.area,
      contactPhone: bundle.team.contactPhone,
      description: bundle.team.description,
      captainName: RegistrationRules.captainName(bundle.players),
      players: bundle.players,
      showPlayerPhotos: r.showPlayerPhotos,
      status: status,
      syncState: syncNow,
      createdAt: clock().toUtc(),
    );
    await put(reg);
    await logEvent(reg, 'submitted', user);
    return SubmitResult(registration: reg, queued: markSending);
  }

  TeamSport _sportOf(RegistrationTournamentInfo? t, List<TeamPlayer> players) {
    if (t != null) return t.sport;
    for (final p in players) {
      if (Positions.cricket.contains(p.position)) return TeamSport.cricket;
    }
    return TeamSport.football;
  }

  @override
  Future<Registration> updatePlayers({
    required String registrationId,
    required List<TeamPlayer> players,
    required bool showPlayerPhotos,
    String? description,
    TeamImages images = const TeamImages.none(),
  }) async {
    final user = this.user();
    final reg = registrationById(registrationId);
    if (reg == null) throw regError(RegistrationErrorKind.notFound);
    if (reg.applicantId != user.id) throw regError(RegistrationErrorKind.notAllowed);
    final t = await info.load(reg.tournamentId);
    final allowed = t == null
        ? reg.status.isActive
        : RegistrationRules.canEditPlayers(tournament: t.status, registration: reg.status);
    if (!allowed) throw regError(RegistrationErrorKind.editLocked);
    final issues = <RuleIssue>[
      if (RegistrationRules.validateDescription(description) != null)
        RuleIssue.description,
      ...RegistrationRules.validatePlayers(
        players,
        _sportOf(t, players),
        min: t?.minPlayersOrDefault ?? 0,
        max: t?.maxPlayersOrDefault ?? RegistrationRules.hardMaxPlayers,
      ),
    ];
    if (issues.isNotEmpty) throw regError(RegistrationErrorKind.invalid, issues.first);
    final withPaths = [
      for (var i = 0; i < players.length; i++)
        players[i].copyWith(
          sortOrder: i,
          photoPath: images.playerPhotos.containsKey(players[i].id)
              ? '${reg.applicantId}/${reg.teamId}/${players[i].id}.jpg'
              : players[i].photoPath,
        ),
    ];
    if (withPaths.where((p) => p.photoPath != null).length >
        RegistrationRules.maxPhotosPerRegistration) {
      throw regError(RegistrationErrorKind.invalid);
    }
    for (final e in images.playerPhotos.entries) {
      await store.images.put(TeamImageKeys.player(e.key), e.value);
    }
    final text = RegistrationRules.clean(description, maxLength: 200);
    final newDescription = text.isEmpty ? null : text;
    final playersChanged =
        withPaths.length != reg.players.length ||
            [for (var i = 0; i < withPaths.length; i++) withPaths[i] == reg.players[i]]
                .contains(false);
    final updated = reg.copyWith(
      players: withPaths,
      captainName: RegistrationRules.captainName(withPaths),
      showPlayerPhotos: showPlayerPhotos,
      description: newDescription,
      syncState: syncNow,
      syncReason: null,
    );
    await put(updated);
    final teamOnly = !playersChanged && newDescription != reg.description;
    await logEvent(updated, teamOnly ? 'team_changed' : 'players_changed', user);
    return updated;
  }

  @override
  Future<void> withdraw(String registrationId) async {
    final user = this.user();
    final reg = registrationById(registrationId);
    if (reg == null) throw regError(RegistrationErrorKind.notFound);
    if (reg.applicantId != user.id) throw regError(RegistrationErrorKind.notAllowed);
    if (!RegistrationRules.canWithdraw(reg.status)) {
      throw regError(RegistrationErrorKind.illegalStep);
    }
    final updated = reg.copyWith(
      status: RegistrationStatus.withdrawn,
      syncState: syncNow,
      syncReason: null,
    );
    await put(updated);
    await logEvent(updated, 'withdrawn', user);
  }

  @override
  Future<Registration> decide(
    String registrationId,
    RegistrationDecision decision, {
    String? reason,
  }) async {
    final user = this.user();
    final reg = registrationById(registrationId);
    if (reg == null) throw regError(RegistrationErrorKind.notFound);
    if (!canManage(user, reg.tournamentId)) throw regError(RegistrationErrorKind.notAllowed);
    final target = RegistrationRules.applyDecision(reg.status, decision);
    if (target == null) throw regError(RegistrationErrorKind.illegalStep);
    if (RegistrationRules.requiresReason(decision) &&
        !RegistrationRules.isValidReason(reason)) {
      throw regError(RegistrationErrorKind.reasonRequired);
    }
    if (decision == RegistrationDecision.approve) {
      await seed(reg.tournamentId);
      final t = await info.load(reg.tournamentId);
      final approved = regs()
          .where((e) => e.tournamentId == reg.tournamentId && e.status == RegistrationStatus.approved)
          .length;
      if (!RegistrationRules.hasFreePlace(approved, t?.teamLimit)) {
        throw regError(RegistrationErrorKind.noFreePlace);
      }
    }
    final clean = RegistrationRules.cleanReason(reason);
    final updated = reg.copyWith(
      status: target,
      rejectionReason: decision == RegistrationDecision.reject ? clean : null,
      decidedAt: clock().toUtc(),
      syncState: syncNow,
      syncReason: null,
    );
    await put(updated);
    await logEvent(updated, target.code, user, reason: updated.rejectionReason);
    return updated;
  }
}
