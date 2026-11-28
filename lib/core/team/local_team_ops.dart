import 'local_registration_base.dart';
import 'registration_rules.dart';
import 'team_models.dart';

/// Saved teams of the signed-in person.
mixin LocalTeamOps on LocalRegistrationBase {
  // ---- teams ---------------------------------------------------------------

  Future<List<TeamBundle>> myTeams() async {
    final list = store.teams(user().id)
      ..sort((a, b) => a.team.createdAt.compareTo(b.team.createdAt));
    return list;
  }

  Future<TeamBundle?> teamById(String teamId) async {
    for (final b in store.teams(user().id)) {
      if (b.team.id == teamId) return b;
    }
    return null;
  }

  Future<TeamBundle> saveTeam(
    Team team,
    List<TeamPlayer> players, {
    TeamImages images = const TeamImages.none(),
  }) async {
    final user = this.user();
    if (team.ownerId != user.id) throw regError(RegistrationErrorKind.notAllowed);
    final name = RegistrationRules.clean(team.name, maxLength: 40);
    final description = RegistrationRules.clean(team.description, maxLength: 200);
    final phone = team.contactPhone;
    final issues = <RuleIssue>[
      if (RegistrationRules.validateTeamName(team.name) != null) RuleIssue.teamName,
      if (RegistrationRules.validateDescription(team.description) != null)
        RuleIssue.description,
      if (phone != null &&
          phone.isNotEmpty &&
          RegistrationRules.validatePhone(phone) != null)
        RuleIssue.phone,
      ...RegistrationRules.validatePlayers(players, team.sport),
    ];
    if (issues.isNotEmpty) {
      throw regError(RegistrationErrorKind.invalid, issues.first);
    }
    final teams = store.teams(user.id);
    final index = teams.indexWhere((b) => b.team.id == team.id);
    if (index < 0 && teams.length >= RegistrationRules.maxTeamsPerOwner) {
      throw regError(RegistrationErrorKind.tooManyTeams);
    }
    final key = RegistrationRules.nameKey(name);
    if (teams.any((b) =>
        b.team.id != team.id && RegistrationRules.nameKey(b.team.name) == key)) {
      throw regError(RegistrationErrorKind.duplicateName);
    }
    if (!saveLimiter.tryAcquire()) throw regError(RegistrationErrorKind.rateLimited);

    final saved = team.copyWith(
      name: name,
      description: description.isEmpty ? null : description,
      logoPath: images.logo != null ? '${user.id}/${team.id}.jpg' : team.logoPath,
      updatedAt: clock().toUtc(),
    );
    final savedPlayers = [
      for (var i = 0; i < players.length; i++)
        players[i].copyWith(
          sortOrder: i,
          photoPath: images.playerPhotos.containsKey(players[i].id)
              ? '${user.id}/${team.id}/${players[i].id}.jpg'
              : players[i].photoPath,
        ),
    ];
    final bundle = TeamBundle(saved, savedPlayers);
    if (index >= 0) {
      teams[index] = bundle;
    } else {
      teams.add(bundle);
    }
    await store.saveTeams(user.id, teams);
    final logo = images.logo;
    if (logo != null) await store.images.put(TeamImageKeys.logo(team.id), logo);
    for (final e in images.playerPhotos.entries) {
      await store.images.put(TeamImageKeys.player(e.key), e.value);
    }
    return bundle;
  }

  Future<void> deleteTeam(String teamId) async {
    final user = this.user();
    if (regs().any((r) => r.teamId == teamId && r.status.isActive)) {
      throw regError(RegistrationErrorKind.teamInUse);
    }
    final teams = store.teams(user.id);
    final gone = teams.where((b) => b.team.id == teamId).toList();
    if (gone.isEmpty) throw regError(RegistrationErrorKind.notFound);
    teams.removeWhere((b) => b.team.id == teamId);
    await store.saveTeams(user.id, teams);
    await store.images.remove(TeamImageKeys.logo(teamId));
    for (final p in gone.first.players) {
      await store.images.remove(TeamImageKeys.player(p.id));
    }
  }
}
