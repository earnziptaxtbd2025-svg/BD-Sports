import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/fixture.dart';
import 'fixture_data_models.dart';
import 'fixture_ports.dart';

/// Production [FixtureRemote] on top of the app's existing Supabase client.
///
/// ADAPT the assumed column names in the two `select` calls below to your
/// schema (tournaments: name, sport, logo_url, location_name, start_date,
/// end_date, status, registration_status, team_limit; teams: name, logo_path,
/// location_name, captain_name, player_count). Fixture writes go ONLY through
/// the RPCs of the migration; permissions and approval are verified on the
/// server again, the client checks are for UX.
class SupabaseFixtureRepository implements FixtureRemote {
  SupabaseFixtureRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<ManagedTournament>> loadManagedTournaments() {
    return _guard(() async {
      final userId = _client.auth.currentUser?.id;
      if (userId == null) {
        throw const FixtureRemoteException(FixtureRemoteFailure.unauthorized);
      }
      final rows = await _client
          .from('tournaments')
          .select('id, name, sport, logo_url, location_name, start_date, '
              'end_date, status, registration_status, team_limit')
          .eq('organizer_id', userId)
          .order('created_at', ascending: false)
          .limit(100);
      final ids = <String>[for (final r in rows) r['id'].toString()];
      final counts = <String, int>{};
      if (ids.isNotEmpty) {
        final regs = await _client
            .from('team_registrations')
            .select('tournament_id')
            .inFilter('tournament_id', ids)
            .eq('status', 'approved');
        for (final r in regs) {
          final id = r['tournament_id'].toString();
          counts[id] = (counts[id] ?? 0) + 1;
        }
      }
      return <ManagedTournament>[
        for (final r in rows)
          ManagedTournament(
            id: r['id'].toString(),
            name: (r['name'] ?? '').toString(),
            sport: (r['sport'] ?? 'football').toString(),
            status: (r['status'] ?? '').toString(),
            registrationStatus: (r['registration_status'] ?? '').toString(),
            approvedTeams: counts[r['id'].toString()] ?? 0,
            logoUrl: r['logo_url'] as String?,
            location: r['location_name'] as String?,
            startDate: DateTime.tryParse((r['start_date'] ?? '').toString())?.toUtc(),
            endDate: DateTime.tryParse((r['end_date'] ?? '').toString())?.toUtc(),
            teamLimit: r['team_limit'] as int?,
          ),
      ];
    });
  }

  @override
  Future<List<ApprovedTeam>> loadApprovedTeams(String tournamentId) {
    return _guard(() async {
      final rows = await _client
          .from('team_registrations')
          .select('team_id, teams(name, logo_path, location_name, '
              'captain_name, player_count)')
          .eq('tournament_id', tournamentId)
          .eq('status', 'approved');
      final teams = <ApprovedTeam>[];
      for (final r in rows) {
        final t = r['teams'];
        if (t is! Map) continue;
        teams.add(ApprovedTeam(
          teamId: r['team_id'].toString(),
          name: (t['name'] ?? '').toString(),
          logoPath: t['logo_path'] as String?,
          location: t['location_name'] as String?,
          captainName: t['captain_name'] as String?,
          playerCount: t['player_count'] as int?,
        ));
      }
      teams.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return teams;
    });
  }

  @override
  Future<FixturePlan?> loadFixture(String tournamentId, {int? version}) {
    return _guard(() async {
      final result = await _client.rpc('load_fixture', params: <String, Object?>{
        'p_tournament_id': tournamentId,
        'p_version': version,
      });
      return result == null ? null : FixturePlan.tryFromJson(result);
    });
  }

  @override
  Future<FixturePlan> confirm(String operationId, FixturePlan plan) =>
      _write('confirm_fixture', operationId, plan);

  @override
  Future<FixturePlan> replace(String operationId, FixturePlan plan) =>
      _write('replace_fixture', operationId, plan);

  Future<FixturePlan> _write(String fn, String operationId, FixturePlan plan) {
    return _guard(() async {
      final result = await _client.rpc(fn, params: <String, Object?>{
        'p_operation_id': operationId,
        'p_payload': plan.toJson(),
      });
      final parsed = FixturePlan.tryFromJson(result);
      if (parsed == null) {
        throw const FixtureRemoteException(FixtureRemoteFailure.unknown);
      }
      return parsed;
    });
  }

  /// Maps transport / server errors to stable [FixtureRemoteException]s so no
  /// raw message or stack trace ever reaches the UI.
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action().timeout(const Duration(seconds: 20));
    } on FixtureRemoteException {
      rethrow;
    } on PostgrestException catch (e) {
      final text = '${e.message} ${e.code ?? ''}'.toLowerCase();
      if (text.contains('unauthorized') || e.code == '42501') {
        throw const FixtureRemoteException(
            FixtureRemoteFailure.unauthorized, 'unauthorized');
      }
      for (final code in const <String>[
        'tournament_not_found',
        'existing_fixture',
        'team_not_approved',
        'invalid_configuration',
        'invalid_fixture',
      ]) {
        if (text.contains(code)) {
          throw FixtureRemoteException(
            code == 'tournament_not_found'
                ? FixtureRemoteFailure.notFound
                : FixtureRemoteFailure.rejected,
            code,
          );
        }
      }
      throw const FixtureRemoteException(FixtureRemoteFailure.unknown);
    } on SocketException {
      throw const FixtureRemoteException(FixtureRemoteFailure.offline);
    } on TimeoutException {
      throw const FixtureRemoteException(FixtureRemoteFailure.offline);
    } on AuthException {
      throw const FixtureRemoteException(FixtureRemoteFailure.unauthorized, 'unauthorized');
    } on Object {
      throw const FixtureRemoteException(FixtureRemoteFailure.unknown);
    }
  }
}

/// Default [FixtureAccess] using `tournaments.organizer_id`. Replace with the
/// project's AccessPolicy / tournament-role check. UI only: the server decides.
class SupabaseFixtureAccess implements FixtureAccess {
  SupabaseFixtureAccess(this._client);

  final SupabaseClient _client;

  @override
  String? get currentUserId => _client.auth.currentUser?.id;

  @override
  Future<bool> canManage(String tournamentId) async {
    final userId = currentUserId;
    if (userId == null) return false;
    try {
      final row = await _client
          .from('tournaments')
          .select('id')
          .eq('id', tournamentId)
          .eq('organizer_id', userId)
          .maybeSingle();
      return row != null;
    } on Object {
      return false;
    }
  }
}
