import 'dart:convert';

import '../domain/fixture.dart';
import '../domain/fixture_enums.dart';
import '../domain/json_read.dart';
import 'fixture_data_models.dart';
import 'fixture_draft_store.dart';
import 'fixture_ports.dart';

/// Device-side persistence (offline-first): drafts, every fixture version, and
/// cached tournament / team lists. Damaged stored data is ignored, never fatal.
class LocalFixtureRepository {
  LocalFixtureRepository(this._store) : _drafts = FixtureDraftStore(_store);

  final KeyValueStore _store;
  final FixtureDraftStore _drafts;

  static String _plansKey(String t) => 'fixture.v1.plans.$t';
  static String _teamsKey(String t) => 'fixture.v1.teams.$t';
  static const String _tournamentsKey = 'fixture.v1.tournaments';

  Future<Object?> _readJson(String key) async {
    final text = await _store.read(key);
    if (text == null || text.isEmpty) return null;
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }

  // ---- drafts ---------------------------------------------------------------

  Future<FixtureDraft?> loadDraft(String tournamentId) => _drafts.load(tournamentId);

  Future<void> saveDraft(FixtureDraft draft) => _drafts.save(draft);

  Future<void> clearDraft(String tournamentId) => _drafts.clear(tournamentId);

  // ---- fixtures (all versions) -------------------------------------------------

  /// Every stored version, newest first.
  Future<List<FixturePlan>> plans(String tournamentId) async {
    final decoded = await _readJson(_plansKey(tournamentId));
    if (decoded is! List) return <FixturePlan>[];
    final list = <FixturePlan>[];
    for (final item in decoded) {
      final plan = FixturePlan.tryFromJson(item);
      if (plan != null && plan.fixture.tournamentId == tournamentId) {
        list.add(plan);
      }
    }
    list.sort((a, b) => b.fixture.version.compareTo(a.fixture.version));
    return list;
  }

  Future<void> _savePlans(String tournamentId, List<FixturePlan> plans) =>
      _store.write(
        _plansKey(tournamentId),
        jsonEncode(plans.map((p) => p.toJson()).toList()),
      );

  Future<FixturePlan?> currentConfirmed(String tournamentId) async {
    for (final plan in await plans(tournamentId)) {
      if (plan.fixture.status == FixtureStatus.confirmed) return plan;
    }
    return null;
  }

  Future<int> latestVersion(String tournamentId) async {
    final list = await plans(tournamentId);
    return list.isEmpty ? 0 : list.first.fixture.version;
  }

  /// Stores [plan] as the active confirmed fixture; older confirmed versions
  /// become `superseded` (history is kept, never deleted).
  Future<void> storeConfirmed(FixturePlan plan) async {
    final tournamentId = plan.fixture.tournamentId;
    final existing = await plans(tournamentId);
    final next = <FixturePlan>[
      plan,
      for (final p in existing)
        if (p.fixture.id != plan.fixture.id)
          p.fixture.status == FixtureStatus.confirmed
              ? p.copyWithFixture(p.fixture.copyWith(status: FixtureStatus.superseded))
              : p,
    ];
    await _savePlans(tournamentId, next);
  }

  /// Replaces the local copy with the server's authoritative response
  /// (the server may assign a different version number).
  Future<void> applyServerPlan(FixturePlan serverPlan) async {
    final tournamentId = serverPlan.fixture.tournamentId;
    final existing = await plans(tournamentId);
    final next = <FixturePlan>[
      serverPlan,
      for (final p in existing)
        if (p.fixture.id != serverPlan.fixture.id) p,
    ]..sort((a, b) => b.fixture.version.compareTo(a.fixture.version));
    await _savePlans(tournamentId, next);
  }

  // ---- cached lists ------------------------------------------------------------

  Future<void> cacheTournaments(List<ManagedTournament> list) => _store.write(
        _tournamentsKey,
        jsonEncode(list.map((t) => t.toJson()).toList()),
      );

  Future<List<ManagedTournament>> cachedTournaments() async {
    final decoded = await _readJson(_tournamentsKey);
    if (decoded is! List) return <ManagedTournament>[];
    return <ManagedTournament>[
      for (final item in decoded)
        if (JsonRead.guard(() => ManagedTournament.fromJson(item))
            case final ManagedTournament t)
          t,
    ];
  }

  Future<void> cacheTeams(String tournamentId, List<ApprovedTeam> teams) =>
      _store.write(
        _teamsKey(tournamentId),
        jsonEncode(teams.map((t) => t.toJson()).toList()),
      );

  Future<List<ApprovedTeam>> cachedTeams(String tournamentId) async {
    final decoded = await _readJson(_teamsKey(tournamentId));
    if (decoded is! List) return <ApprovedTeam>[];
    return <ApprovedTeam>[
      for (final item in decoded)
        if (JsonRead.guard(() => ApprovedTeam.fromJson(item))
            case final ApprovedTeam t)
          t,
    ];
  }
}
