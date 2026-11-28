import 'dart:convert';
import 'dart:typed_data';

import 'package:bd_sports/core/auth/app_user.dart';
import 'package:bd_sports/core/sync/outbox.dart';
import 'package:bd_sports/core/sync/sync_handler.dart';
import 'package:bd_sports/core/team/local_registration_repository.dart';
import 'package:bd_sports/core/team/registration_models.dart';
import 'package:bd_sports/core/team/registration_store.dart';
import 'package:bd_sports/core/team/registration_sync_handlers.dart';
import 'package:bd_sports/core/team/supabase_registration_repository.dart';
import 'package:bd_sports/core/team/team_image_store.dart';
import 'package:bd_sports/core/team/team_models.dart';
import 'package:bd_sports/core/team/tournament_info_source.dart';
import 'package:bd_sports/core/tournament/tournament_status.dart';
import 'package:bd_sports/core/util/uuid.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:bd_sports/core/auth/account_role.dart';
import 'package:bd_sports/core/auth/tournament_role.dart';
import 'package:bd_sports/core/sync/pending_operation.dart';

class _Rpc implements RegistrationRpc {
  @override
  String? userId = 'u1';
  final List<(String, Map<String, dynamic>)> calls = [];
  final List<(String, String)> uploads = [];
  Object? error;
  Object? answer;

  @override
  Future<Object?> call(String function, Map<String, dynamic> params) async {
    calls.add((function, params));
    if (error != null) throw error!;
    return answer;
  }

  @override
  Future<List<Map<String, dynamic>>> query(String table,
          {String columns = '*',
          Map<String, Object>? equals,
          String? inColumn,
          List<String>? inValues}) async =>
      const [];

  @override
  Future<void> deleteRow(String table, String id) async {}

  @override
  Future<void> upload(String bucket, String path, Uint8List bytes) async {
    if (error != null) throw error!;
    uploads.add((bucket, path));
  }
}

class _Info implements TournamentInfoSource {
  @override
  Future<RegistrationTournamentInfo?> load(String id) async =>
      RegistrationTournamentInfo(
        id: id,
        title: 'Cup',
        sport: TeamSport.football,
        status: TournamentStatus.registrationOpen,
        teamLimit: 4,
        minPlayers: 7,
        maxPlayers: 15,
      );
}

PendingOperation _op(String type, Map<String, dynamic> payload) =>
    PendingOperation(
      id: newUuid(),
      type: type,
      payload: payload,
      createdAt: DateTime.utc(2026),
    );

AppUser _user(String id, {bool org = false}) => AppUser(
      id: id,
      displayName: id,
      accountRole: AccountRole.member,
      tournamentRoles: {if (org) 't1': {TournamentRole.organizer}},
      isSuspended: false,
    );

void main() {
  late LocalRegistrationRepository local;
  late List<(String, Map<String, dynamic>)> queued;
  late SupabaseRegistrationRepository repo;
  late _Rpc rpc;
  AppUser current = _user('u1');

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    current = _user('u1');
    local = LocalRegistrationRepository(
      store: LocalRegistrationStore(prefs, TeamImageStore(prefs)),
      currentUser: () => current,
      info: _Info(),
      markSending: true,
    );
    queued = [];
    rpc = _Rpc();
    repo = SupabaseRegistrationRepository(
      local: local,
      rpc: rpc,
      enqueue: (t, p) async => queued.add((t, p)),
      currentUserId: () => current.id,
    );
  });

  Team team() => Team(
        id: newUuid(),
        ownerId: 'u1',
        name: 'Alpha FC',
        sport: TeamSport.football,
        contactPhone: '01712345678',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );

  List<TeamPlayer> squad() => [
        for (var i = 1; i <= 8; i++)
          TeamPlayer(
            id: newUuid(),
            fullName: 'Player Name $i',
            jerseyNumber: i,
            position: 'MF',
            isCaptain: i == 1,
          ),
      ];

  test('submit enqueues team, logo and registration in order', () async {
    final r = await repo.submit(SubmitRequest(
      registrationId: newUuid(),
      tournamentId: 't1',
      team: team(),
      players: squad(),
      images: TeamImages(logo: Uint8List.fromList([1, 2, 3])),
    ));
    expect(r.queued, isTrue);
    expect(r.registration.syncState, RegistrationSyncState.sending);
    expect(queued.map((e) => e.$1), [
      'team.save',
      'team.logo',
      'registration.submit',
    ]);
    final submit = queued.last.$2;
    expect(submit['tournament_id'], 't1');
    expect(submit['show_photos'], false);
    expect((submit['players'] as List).length, 8);
  });

  test('decide payload carries the old status', () async {
    final r = await repo.submit(SubmitRequest(
      registrationId: newUuid(),
      tournamentId: 't1',
      team: team(),
      players: squad(),
      images: TeamImages(logo: Uint8List.fromList([1])),
    ));
    current = _user('org', org: true);
    queued.clear();
    await repo.decide(r.registration.id, RegistrationDecision.reject,
        reason: 'Not enough details');
    expect(queued.single.$1, 'registration.decide');
    expect(queued.single.$2['decision'], 'reject');
    expect(queued.single.$2['from'], 'pending');
    expect(queued.single.$2['reason'], 'Not enough details');
  });

  test('handler: submit success stores the real status', () async {
    final r = await repo.submit(SubmitRequest(
      registrationId: newUuid(),
      tournamentId: 't1',
      team: team(),
      players: squad(),
      images: TeamImages(logo: Uint8List.fromList([1])),
    ));
    rpc.answer = 'waitlisted';
    final handler = RegistrationSyncHandler(rpc, local);
    final op = _op('registration.submit', queued.last.$2);
    expect(await handler.handle(op), isA<SyncSuccess>());
    expect(rpc.calls.single.$1, 'submit_registration');
    expect(rpc.calls.single.$2['p_change_id'], op.id);
    final stored = local.registrationById(r.registration.id)!;
    expect(stored.status, RegistrationStatus.waitlisted);
    expect(stored.syncState, RegistrationSyncState.synced);
  });

  test('handler: refusal marks notAccepted; a decision is restored', () async {
    final r = await repo.submit(SubmitRequest(
      registrationId: newUuid(),
      tournamentId: 't1',
      team: team(),
      players: squad(),
      images: TeamImages(logo: Uint8List.fromList([1])),
    ));
    current = _user('org', org: true);
    await repo.decide(r.registration.id, RegistrationDecision.approve);
    final decide = queued.last.$2;
    rpc.error = PostgrestException(message: 'not allowed', code: '42501');
    final result =
        await RegistrationSyncHandler(rpc, local).handle(_op('registration.decide', decide));
    expect(result, isA<SyncRejected>());
    final stored = local.registrationById(r.registration.id)!;
    expect(stored.status, RegistrationStatus.pending);
    expect(stored.syncState, RegistrationSyncState.notAccepted);
    expect(stored.syncReason, isNotEmpty);
  });

  test('handlers: not signed in gives SyncRetry', () async {
    rpc.userId = null;
    expect(
      await TeamSaveSyncHandler(rpc).handle(_op('team.save', {'team': {}, 'players': []})),
      isA<SyncRetry>(),
    );
    expect(
      await RegistrationSyncHandler(rpc, local)
          .handle(_op('registration.withdraw', {'registration_id': 'x'})),
      isA<SyncRetry>(),
    );
  });

  test('handler: unknown error is retried', () async {
    rpc.error = Exception('socket');
    expect(
      await TeamSaveSyncHandler(rpc).handle(_op('team.save', {'team': {}, 'players': []})),
      isA<SyncRetry>(),
    );
  });

  test('image handler uploads to the right path and checks size', () async {
    final handler = TeamImageSyncHandler(rpc);
    final ok = await handler.handle(_op('team.logo', {
      'team_id': 't9',
      'base64': base64Encode([1, 2, 3]),
    }));
    expect(ok, isA<SyncSuccess>());
    expect(rpc.uploads.single, ('team-logos', 'u1/t9.jpg'));
    final photo = await handler.handle(_op('team.player_photo', {
      'team_id': 't9',
      'player_id': 'p1',
      'base64': base64Encode([1]),
    }));
    expect(photo, isA<SyncSuccess>());
    expect(rpc.uploads.last, ('player-photos', 'u1/t9/p1.jpg'));
    final big = await handler.handle(_op('team.player_photo', {
      'team_id': 't9',
      'player_id': 'p1',
      'base64': base64Encode(List.filled(200 * 1024, 1)),
    }));
    expect(big, isA<SyncRejected>());
    expect(await handler.handle(_op('team.logo', {'team_id': 't', 'base64': '***'})),
        isA<SyncRejected>());
  });

  test('every operation type has a handler', () {
    final map = registrationSyncHandlers(rpc, local);
    expect(map.keys.toSet(), {
      'team.save',
      'team.delete',
      'team.logo',
      'team.player_photo',
      'registration.submit',
      'registration.players',
      'registration.withdraw',
      'registration.decide',
    });
  });
}
