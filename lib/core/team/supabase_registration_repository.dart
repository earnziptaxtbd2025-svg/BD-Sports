import 'dart:convert';

import '../location/area_location.dart';
import 'local_registration_repository.dart';
import 'registration_models.dart';
import 'registration_repository.dart';
import 'registration_sync_handlers.dart';
import 'team_models.dart';

typedef EnqueueOperation = Future<void> Function(
  String type,
  Map<String, dynamic> payload,
);

/// Reads from Supabase (and keeps the answers), writes local first and sends
/// through the outbox. The same rules run on the phone and on the server.
class SupabaseRegistrationRepository implements RegistrationRepository {
  SupabaseRegistrationRepository({
    required this.local,
    required this.rpc,
    required this.enqueue,
    required this.currentUserId,
  });

  final LocalRegistrationRepository local;
  final RegistrationRpc rpc;
  final EnqueueOperation enqueue;
  final String? Function() currentUserId;

  // ---- teams ---------------------------------------------------------------

  @override
  Future<List<TeamBundle>> myTeams() async {
    final uid = currentUserId();
    if (uid != null) {
      try {
        final rows = await rpc.query(
          'teams',
          columns: '*, team_players(*)',
          equals: {'owner_id': uid},
        );
        final bundles = <TeamBundle>[];
        for (final row in rows) {
          final team = Team.fromJson(row);
          if (team == null) continue;
          final raw = row['team_players'];
          bundles.add(TeamBundle(team, [
            if (raw is List)
              for (final p in raw)
                if (TeamPlayer.fromJson(p) != null) TeamPlayer.fromJson(p)!,
          ]..sort((a, b) => a.sortOrder.compareTo(b.sortOrder))));
        }
        await local.mergeServerTeams(uid, bundles);
      } catch (_) {
        // Offline: the saved copy is used.
      }
    }
    return local.myTeams();
  }

  @override
  Future<TeamBundle?> teamById(String teamId) => local.teamById(teamId);

  Future<void> _enqueueTeam(TeamBundle b, TeamImages images) async {
    await enqueue(TeamSaveSyncHandler.typeSave, {
      'team': b.team.toRpcJson(),
      'players': [for (final p in b.players) p.toJson()],
    });
    final logo = images.logo;
    if (logo != null) {
      await enqueue(TeamImageSyncHandler.typeLogo, {
        'team_id': b.team.id,
        'base64': base64Encode(logo),
      });
    }
    for (final e in images.playerPhotos.entries) {
      await enqueue(TeamImageSyncHandler.typePlayerPhoto, {
        'team_id': b.team.id,
        'player_id': e.key,
        'base64': base64Encode(e.value),
      });
    }
  }

  @override
  Future<TeamBundle> saveTeam(
    Team team,
    List<TeamPlayer> players, {
    TeamImages images = const TeamImages.none(),
  }) async {
    final bundle = await local.saveTeam(team, players, images: images);
    await _enqueueTeam(bundle, images);
    return bundle;
  }

  @override
  Future<void> deleteTeam(String teamId) async {
    await local.deleteTeam(teamId);
    await enqueue(TeamSaveSyncHandler.typeDelete, {'team_id': teamId});
  }

  // ---- registrations -----------------------------------------------------

  Future<void> _refreshRegistrations({
    String? applicantId,
    String? tournamentId,
  }) async {
    try {
      final rows = await rpc.query(
        'tournament_registrations',
        columns: '*, registration_players(*)',
        equals: {
          if (applicantId != null) 'applicant_id': applicantId,
          if (tournamentId != null) 'tournament_id': tournamentId,
        },
      );
      await local.mergeServerRegistrations(
        [
          for (final row in rows)
            if (Registration.fromJson(row) != null) Registration.fromJson(row)!,
        ],
        applicantId: applicantId,
        tournamentId: tournamentId,
      );
    } catch (_) {
      // Offline: the saved copy is used.
    }
  }

  @override
  Future<List<Registration>> myRegistrations() async {
    final uid = currentUserId();
    if (uid != null) await _refreshRegistrations(applicantId: uid);
    return local.myRegistrations();
  }

  @override
  Future<List<Registration>> registrationsFor(String tournamentId) async {
    await _refreshRegistrations(tournamentId: tournamentId);
    return local.registrationsFor(tournamentId);
  }

  @override
  Future<SubmitResult> submit(SubmitRequest request) async {
    final result = await local.submit(request);
    if (!result.queued) return result;
    final bundle = await local.teamById(request.team.id);
    if (bundle != null) await _enqueueTeam(bundle, request.images);
    final reg = result.registration;
    await enqueue(RegistrationSyncHandler.typeSubmit, {
      'registration_id': reg.id,
      'tournament_id': reg.tournamentId,
      'team_id': reg.teamId,
      'team': {
        'name': reg.teamName,
        'logo_path': reg.logoPath,
        'description': reg.description,
        'area': reg.area?.toJson(),
        'contact_phone': reg.contactPhone,
      },
      'players': [for (final p in reg.players) p.toJson()],
      'show_photos': reg.showPlayerPhotos,
    });
    return result;
  }

  @override
  Future<Registration> updatePlayers({
    required String registrationId,
    required List<TeamPlayer> players,
    required bool showPlayerPhotos,
    String? description,
    TeamImages images = const TeamImages.none(),
  }) async {
    final reg = await local.updatePlayers(
      registrationId: registrationId,
      players: players,
      showPlayerPhotos: showPlayerPhotos,
      description: description,
      images: images,
    );
    for (final e in images.playerPhotos.entries) {
      await enqueue(TeamImageSyncHandler.typePlayerPhoto, {
        'team_id': reg.teamId,
        'player_id': e.key,
        'base64': base64Encode(e.value),
      });
    }
    await enqueue(RegistrationSyncHandler.typePlayers, {
      'registration_id': reg.id,
      'players': [for (final p in reg.players) p.toJson()],
      'show_photos': reg.showPlayerPhotos,
      'description': reg.description,
    });
    return reg;
  }

  @override
  Future<void> withdraw(String registrationId) async {
    final before = local.registrationById(registrationId);
    await local.withdraw(registrationId);
    await enqueue(RegistrationSyncHandler.typeWithdraw, {
      'registration_id': registrationId,
      'from': before?.status.code,
    });
  }

  @override
  Future<Registration> decide(
    String registrationId,
    RegistrationDecision decision, {
    String? reason,
  }) async {
    final before = local.registrationById(registrationId);
    final reg = await local.decide(registrationId, decision, reason: reason);
    await enqueue(RegistrationSyncHandler.typeDecide, {
      'registration_id': registrationId,
      'decision': decision.code,
      'reason': reg.rejectionReason,
      'from': before?.status.code,
    });
    return reg;
  }

  // ---- public reads --------------------------------------------------------

  static String? _s(Object? v) => v is String && v.isNotEmpty ? v : null;

  List<PublicPlayer> _players(Iterable<Map<String, dynamic>> rows) {
    final list = <PublicPlayer>[];
    for (final r in rows) {
      final id = _s(r['player_id'] ?? r['id']);
      final name = _s(r['full_name']);
      final jersey = r['jersey_number'];
      final position = _s(r['position']);
      if (id == null || name == null || jersey is! int || position == null) continue;
      list.add(PublicPlayer(
        id: id,
        fullName: name,
        jerseyNumber: jersey,
        position: position,
        isCaptain: r['is_captain'] == true,
        photoPath: _s(r['photo_path']),
      ));
    }
    list.sort((a, b) => a.jerseyNumber.compareTo(b.jerseyNumber));
    return list;
  }

  @override
  Future<List<PublicTeamView>> approvedTeams(String tournamentId) async {
    try {
      final teams = await rpc.query(
        'registered_teams_public',
        equals: {'tournament_id': tournamentId},
      );
      final ids = [for (final t in teams) '${t['registration_id']}'];
      final players = ids.isEmpty
          ? <Map<String, dynamic>>[]
          : await rpc.query(
              'registered_players_public',
              inColumn: 'registration_id',
              inValues: ids,
            );
      final views = <PublicTeamView>[
        for (final t in teams)
          PublicTeamView(
            teamId: '${t['team_id']}',
            registrationId: '${t['registration_id']}',
            tournamentId: tournamentId,
            name: '${t['team_name']}',
            logoPath: _s(t['logo_path']),
            area: AreaLocation.fromJson(t['area']),
            captainName: _s(t['captain_name']),
            players: _players(
              players.where((p) => '${p['registration_id']}' == '${t['registration_id']}'),
            ),
          ),
      ];
      await local.saveApprovedCache(tournamentId, views);
      return views;
    } catch (_) {
      final cached = local.cachedApproved(tournamentId);
      return cached.isNotEmpty ? cached : local.approvedTeams(tournamentId);
    }
  }

  @override
  Future<PublicTeamView?> publicTeam(String teamId) async {
    try {
      final rows = await rpc.query('teams_public', equals: {'id': teamId});
      if (rows.isNotEmpty) {
        final t = rows.first;
        final players = await rpc.query(
          'team_players_public',
          equals: {'team_id': teamId},
        );
        final list = _players(players);
        return PublicTeamView(
          teamId: teamId,
          name: '${t['name']}',
          logoPath: _s(t['logo_path']),
          area: AreaLocation.fromJson(t['area']),
          description: _s(t['description']),
          captainName: list.where((p) => p.isCaptain).map((p) => p.fullName).firstOrNull,
          players: list,
        );
      }
    } catch (_) {
      // Offline: try the saved copy.
    }
    return local.publicTeam(teamId);
  }

  @override
  Future<List<RegistrationEvent>> history(String registrationId) async {
    try {
      final rows = await rpc.query(
        'registration_history',
        equals: {'registration_id': registrationId},
      );
      final events = [
        for (final r in rows)
          if (RegistrationEvent.fromJson(r) != null) RegistrationEvent.fromJson(r)!,
      ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      if (events.isNotEmpty) return events;
    } catch (_) {
      // Offline: use the local history.
    }
    return local.history(registrationId);
  }
}
