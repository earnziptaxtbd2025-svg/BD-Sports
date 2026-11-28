import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';
import '../providers/backend_provider.dart';
import '../storage/shared_preferences_provider.dart';
import '../tournament/tournament_status.dart';
import 'registration_models.dart';
import 'team_models.dart';

/// Where the registration screens read tournament details from.
/// Step 1.3 will replace the default source.
abstract interface class TournamentInfoSource {
  Future<RegistrationTournamentInfo?> load(String tournamentId);
}

/// Reads the tournaments row (defensively) and keeps the last answer.
class DefaultTournamentInfoSource implements TournamentInfoSource {
  DefaultTournamentInfoSource(this._prefs, {SupabaseClient? client})
      : _client = client;

  final SharedPreferences _prefs;
  final SupabaseClient? _client;

  static String _key(String id) => 'tournament_info_v1_$id';

  RegistrationTournamentInfo? _cached(String id) {
    try {
      final raw = _prefs.getString(_key(id));
      return raw == null
          ? null
          : RegistrationTournamentInfo.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  static int? _int(Object? v) => v is num ? v.toInt() : null;

  static DateTime? _date(Object? v) =>
      v is String ? DateTime.tryParse(v)?.toUtc() : null;

  /// Columns may be missing: every field has a fallback.
  static RegistrationTournamentInfo? fromRow(Object? row) {
    if (row is! Map) return null;
    final id = row['id']?.toString();
    final sport = TeamSport.tryFromCode(row['sport']?.toString());
    final status = TournamentStatus.tryFromCode(row['status']?.toString());
    if (id == null || sport == null || status == null) return null;
    return RegistrationTournamentInfo(
      id: id,
      title: (row['title'] ?? row['name'] ?? '').toString(),
      sport: sport,
      status: status,
      startDate: _date(row['start_date']),
      endDate: _date(row['end_date']),
      feeTaka: _int(row['registration_fee']) ?? 0,
      teamLimit: _int(row['team_limit']),
      minPlayers: _int(row['min_players']),
      maxPlayers: _int(row['max_players']),
      registrationDeadline: _date(row['registration_deadline']),
      areaSummary: row['area_summary']?.toString(),
    );
  }

  @override
  Future<RegistrationTournamentInfo?> load(String tournamentId) async {
    final client = _client;
    if (client != null) {
      try {
        final row = await client
            .from('tournaments')
            .select()
            .eq('id', tournamentId)
            .maybeSingle()
            .timeout(const Duration(seconds: 10));
        final info = fromRow(row);
        if (info != null) {
          await _prefs.setString(_key(tournamentId), jsonEncode(info.toJson()));
          return info;
        }
      } catch (_) {
        // Offline or the columns are missing: use the saved copy.
      }
    }
    return _cached(tournamentId);
  }
}

/// Developer builds only: the ids `demo` and `demo-full`.
class DemoTournamentInfoSource implements TournamentInfoSource {
  const DemoTournamentInfoSource();

  static const String demoId = 'demo';
  static const String fullId = 'demo-full';

  static bool isDemo(String id) => id == demoId || id == fullId;

  @override
  Future<RegistrationTournamentInfo?> load(String tournamentId) async {
    if (!isDemo(tournamentId)) return null;
    final start = DateTime.now().toUtc().add(const Duration(days: 14));
    return RegistrationTournamentInfo(
      id: tournamentId,
      title: tournamentId == fullId ? 'Demo Cup (full)' : 'Demo Cup',
      sport: TeamSport.football,
      status: TournamentStatus.registrationOpen,
      startDate: start,
      endDate: start.add(const Duration(days: 7)),
      feeTaka: 500,
      teamLimit: tournamentId == fullId ? 1 : 4,
      minPlayers: 7,
      maxPlayers: 15,
      areaSummary: 'Dhaka',
    );
  }
}

/// Tries the sources in order.
class ChainedTournamentInfoSource implements TournamentInfoSource {
  const ChainedTournamentInfoSource(this._sources);

  final List<TournamentInfoSource> _sources;

  @override
  Future<RegistrationTournamentInfo?> load(String tournamentId) async {
    for (final source in _sources) {
      final info = await source.load(tournamentId);
      if (info != null) return info;
    }
    return null;
  }
}

final tournamentInfoSourceProvider = Provider<TournamentInfoSource>((ref) {
  final backend = ref.watch(backendConfiguredProvider);
  return ChainedTournamentInfoSource([
    if (Env.devToolsEnabled) const DemoTournamentInfoSource(),
    DefaultTournamentInfoSource(
      ref.watch(sharedPreferencesProvider),
      client: backend ? Supabase.instance.client : null,
    ),
  ]);
});

final tournamentInfoProvider =
    FutureProvider.family<RegistrationTournamentInfo?, String>(
  (ref, id) => ref.watch(tournamentInfoSourceProvider).load(id),
);
