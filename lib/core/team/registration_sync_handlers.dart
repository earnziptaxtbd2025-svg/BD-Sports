import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../auth/profile_sync_handler.dart';
import '../sync/sync_handler.dart';
import 'local_registration_repository.dart';
import 'registration_models.dart';
import 'registration_rules.dart';
import '../sync/pending_operation.dart';

/// The calls to the server. Handlers get this small interface, so tests need
/// no network.
abstract interface class RegistrationRpc {
  /// Null when nobody is signed in.
  String? get userId;

  Future<Object?> call(String function, Map<String, dynamic> params);

  Future<List<Map<String, dynamic>>> query(
    String table, {
    String columns = '*',
    Map<String, Object>? equals,
    String? inColumn,
    List<String>? inValues,
  });

  Future<void> deleteRow(String table, String id);

  Future<void> upload(String bucket, String path, Uint8List bytes);
}

class SupabaseRegistrationRpc implements RegistrationRpc {
  SupabaseRegistrationRpc(this._client);

  factory SupabaseRegistrationRpc.fromInstance() =>
      SupabaseRegistrationRpc(Supabase.instance.client);

  final SupabaseClient _client;

  @override
  String? get userId => _client.auth.currentUser?.id;

  @override
  Future<Object?> call(String function, Map<String, dynamic> params) =>
      _client.rpc(function, params: params);

  @override
  Future<List<Map<String, dynamic>>> query(
    String table, {
    String columns = '*',
    Map<String, Object>? equals,
    String? inColumn,
    List<String>? inValues,
  }) async {
    var q = _client.from(table).select(columns);
    for (final e in (equals ?? const <String, Object>{}).entries) {
      q = q.eq(e.key, e.value);
    }
    if (inColumn != null && inValues != null) q = q.inFilter(inColumn, inValues);
    final rows = await q.timeout(const Duration(seconds: 12));
    return [for (final r in rows) Map<String, dynamic>.from(r)];
  }

  @override
  Future<void> deleteRow(String table, String id) async {
    await _client.from(table).delete().eq('id', id);
  }

  @override
  Future<void> upload(String bucket, String path, Uint8List bytes) async {
    await _client.storage.from(bucket).uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        );
  }
}

/// Server errors: final ones are rejected, the rest is tried again.
SyncResult classifyRegistrationError(Object e) {
  if (e is PostgrestException) return classifyDatabaseError(e.code, e.message);
  if (e is StorageException) {
    const final4xx = {'400', '401', '403', '404', '409', '413', '415'};
    return final4xx.contains(e.statusCode)
        ? SyncRejected(e.message)
        : SyncRetry(e.message);
  }
  return SyncRetry(e.toString());
}

String _reason(SyncResult r) => r is SyncRejected ? r.reason : '';

Map<String, dynamic> _map(Object? v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

/// team.save and team.delete.
class TeamSaveSyncHandler implements SyncHandler {
  TeamSaveSyncHandler(this._rpc);

  static const String typeSave = 'team.save';
  static const String typeDelete = 'team.delete';

  final RegistrationRpc _rpc;

  @override
  Future<SyncResult> handle(PendingOperation operation) async {
    if (_rpc.userId == null) return const SyncRetry('Not signed in');
    final p = operation.payload;
    try {
      if (operation.type == typeDelete) {
        await _rpc.deleteRow('teams', '${p['team_id']}');
      } else {
        await _rpc.call('upsert_team', {
          'p_team': _map(p['team']),
          'p_players': p['players'] ?? <Object?>[],
        });
      }
      return const SyncSuccess();
    } catch (e) {
      return classifyRegistrationError(e);
    }
  }
}

/// team.logo and team.player_photo.
class TeamImageSyncHandler implements SyncHandler {
  TeamImageSyncHandler(this._rpc);

  static const String typeLogo = 'team.logo';
  static const String typePlayerPhoto = 'team.player_photo';

  final RegistrationRpc _rpc;

  @override
  Future<SyncResult> handle(PendingOperation operation) async {
    final uid = _rpc.userId;
    if (uid == null) return const SyncRetry('Not signed in');
    final p = operation.payload;
    final teamId = '${p['team_id']}';
    final Uint8List bytes;
    try {
      bytes = base64Decode('${p['base64']}');
    } catch (_) {
      return const SyncRejected('Damaged picture');
    }
    final isLogo = operation.type == typeLogo;
    final limit = isLogo
        ? RegistrationRules.maxLogoBytes
        : RegistrationRules.maxPlayerPhotoBytes;
    if (bytes.isEmpty || bytes.length > limit) {
      return const SyncRejected('Picture size not allowed');
    }
    try {
      await _rpc.upload(
        isLogo ? 'team-logos' : 'player-photos',
        isLogo ? '$uid/$teamId.jpg' : '$uid/$teamId/${p['player_id']}.jpg',
        bytes,
      );
      return const SyncSuccess();
    } catch (e) {
      return classifyRegistrationError(e);
    }
  }
}

/// registration.submit, .players, .withdraw and .decide.
class RegistrationSyncHandler implements SyncHandler {
  RegistrationSyncHandler(this._rpc, this._local);

  static const String typeSubmit = 'registration.submit';
  static const String typePlayers = 'registration.players';
  static const String typeWithdraw = 'registration.withdraw';
  static const String typeDecide = 'registration.decide';

  final RegistrationRpc _rpc;
  final LocalRegistrationRepository _local;

  @override
  Future<SyncResult> handle(PendingOperation operation) async {
    if (_rpc.userId == null) return const SyncRetry('Not signed in');
    final p = operation.payload;
    final id = '${p['registration_id']}';
    final from = RegistrationStatus.tryFromCode(p['from'] as String?);
    try {
      switch (operation.type) {
        case typeSubmit:
          final result = await _rpc.call('submit_registration', {
            'p_registration_id': id,
            'p_tournament_id': p['tournament_id'],
            'p_team_id': p['team_id'],
            'p_team': _map(p['team']),
            'p_players': p['players'] ?? <Object?>[],
            'p_show_photos': p['show_photos'] == true,
            'p_change_id': operation.id,
          });
          await _storeStatus(id, result);
        case typePlayers:
          await _rpc.call('update_registration_players', {
            'p_registration_id': id,
            'p_players': p['players'] ?? <Object?>[],
            'p_show_photos': p['show_photos'] == true,
            'p_team': {'description': p['description']},
            'p_change_id': operation.id,
          });
          await _local.markSynced(id);
        case typeWithdraw:
          await _rpc.call('withdraw_registration', {
            'p_registration_id': id,
            'p_change_id': operation.id,
          });
          await _local.markSynced(id);
        case typeDecide:
          final result = await _rpc.call('decide_registration', {
            'p_registration_id': id,
            'p_decision': p['decision'],
            'p_reason': p['reason'],
            'p_change_id': operation.id,
          });
          await _storeStatus(id, result);
        default:
          return SyncRejected('Unknown operation ${operation.type}');
      }
      return const SyncSuccess();
    } catch (e) {
      final result = classifyRegistrationError(e);
      if (result is SyncRejected) {
        await _local.markNotAccepted(id, _reason(result), restoreStatus: from);
      }
      return result;
    }
  }

  /// The server answers with the real status (it may differ from the guess).
  Future<void> _storeStatus(String id, Object? result) async {
    final status = RegistrationStatus.tryFromCode('$result');
    if (status == null) {
      await _local.markSynced(id);
    } else {
      await _local.applyServerStatus(id, status);
    }
  }
}

/// All operation types and their handlers (for main.dart).
Map<String, SyncHandler> registrationSyncHandlers(
  RegistrationRpc rpc,
  LocalRegistrationRepository local,
) {
  final save = TeamSaveSyncHandler(rpc);
  final image = TeamImageSyncHandler(rpc);
  final registration = RegistrationSyncHandler(rpc, local);
  return <String, SyncHandler>{
    TeamSaveSyncHandler.typeSave: save,
    TeamSaveSyncHandler.typeDelete: save,
    TeamImageSyncHandler.typeLogo: image,
    TeamImageSyncHandler.typePlayerPhoto: image,
    RegistrationSyncHandler.typeSubmit: registration,
    RegistrationSyncHandler.typePlayers: registration,
    RegistrationSyncHandler.typeWithdraw: registration,
    RegistrationSyncHandler.typeDecide: registration,
  };
}
