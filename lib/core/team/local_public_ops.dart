import 'local_registration_base.dart';
import 'registration_models.dart';
import 'registration_rules.dart';

/// Reads that the public (or the organizer) may do.
mixin LocalPublicOps on LocalRegistrationBase {
  // ---- public reads --------------------------------------------------------

  Future<List<PublicTeamView>> approvedTeams(String tournamentId) async {
    await seed(tournamentId);
    final list = regs()
        .where((r) => r.tournamentId == tournamentId && r.status == RegistrationStatus.approved)
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return [for (final r in list) RegistrationRules.toPublic(r)];
  }

  Future<PublicTeamView?> publicTeam(String teamId) async {
    final approved = regs()
        .where((r) => r.teamId == teamId && r.status == RegistrationStatus.approved)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (approved.isNotEmpty) return RegistrationRules.toPublic(approved.first);
    final user = currentUser();
    if (user == null) return null;
    for (final b in store.teams(user.id)) {
      if (b.team.id != teamId) continue;
      return PublicTeamView(
        teamId: teamId,
        name: b.team.name,
        logoPath: b.team.logoPath,
        area: b.team.area,
        description: b.team.description,
        captainName: RegistrationRules.captainName(b.players),
        players: [
          for (final p in b.players)
            PublicPlayer(
              id: p.id,
              fullName: p.fullName,
              jerseyNumber: p.jerseyNumber,
              position: p.position,
              isCaptain: p.isCaptain,
            ),
        ],
      );
    }
    return null;
  }

  Future<List<RegistrationEvent>> history(String registrationId) async {
    final user = this.user();
    final reg = registrationById(registrationId);
    if (reg == null) return const [];
    if (reg.applicantId != user.id && !canManage(user, reg.tournamentId)) {
      throw regError(RegistrationErrorKind.notAllowed);
    }
    return store.events().where((e) => e.registrationId == registrationId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }
}
