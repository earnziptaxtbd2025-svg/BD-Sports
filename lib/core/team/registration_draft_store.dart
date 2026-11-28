import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/current_user_provider.dart';
import '../location/area_location.dart';
import '../storage/shared_preferences_provider.dart';
import '../util/uuid.dart';
import 'team_image_store.dart';
import 'team_models.dart';

const Object _keep = Object();

/// The wizard state, saved on the phone after every change.
class RegistrationDraft {
  const RegistrationDraft({
    required this.registrationId,
    required this.tournamentId,
    required this.teamId,
    this.step = 0,
    this.accepted = false,
    this.isNewTeam = true,
    this.teamName = '',
    this.description = '',
    this.area,
    this.contactPhone = '',
    this.logo,
    this.logoPath,
    this.createdAt,
    this.players = const [],
    this.playerPhotos = const {},
    this.showPhotos = false,
  });

  final String registrationId;
  final String tournamentId;
  final String teamId;
  final int step;
  final bool accepted;
  final bool isNewTeam;
  final String teamName;
  final String description;
  final AreaLocation? area;
  final String contactPhone;
  final Uint8List? logo;
  final String? logoPath;
  final DateTime? createdAt;
  final List<TeamPlayer> players;
  final Map<String, Uint8List> playerPhotos;
  final bool showPhotos;

  bool get hasLogo => logo != null || logoPath != null;

  bool get isEmpty =>
      !accepted && teamName.isEmpty && players.isEmpty && description.isEmpty;

  RegistrationDraft copyWith({
    String? teamId,
    int? step,
    bool? accepted,
    bool? isNewTeam,
    String? teamName,
    String? description,
    Object? area = _keep,
    String? contactPhone,
    Object? logo = _keep,
    Object? logoPath = _keep,
    Object? createdAt = _keep,
    List<TeamPlayer>? players,
    Map<String, Uint8List>? playerPhotos,
    bool? showPhotos,
  }) =>
      RegistrationDraft(
        registrationId: registrationId,
        tournamentId: tournamentId,
        teamId: teamId ?? this.teamId,
        step: step ?? this.step,
        accepted: accepted ?? this.accepted,
        isNewTeam: isNewTeam ?? this.isNewTeam,
        teamName: teamName ?? this.teamName,
        description: description ?? this.description,
        area: identical(area, _keep) ? this.area : area as AreaLocation?,
        contactPhone: contactPhone ?? this.contactPhone,
        logo: identical(logo, _keep) ? this.logo : logo as Uint8List?,
        logoPath:
            identical(logoPath, _keep) ? this.logoPath : logoPath as String?,
        createdAt: identical(createdAt, _keep)
            ? this.createdAt
            : createdAt as DateTime?,
        players: players ?? this.players,
        playerPhotos: playerPhotos ?? this.playerPhotos,
        showPhotos: showPhotos ?? this.showPhotos,
      );

  Map<String, dynamic> toJson() => {
        'registration_id': registrationId,
        'tournament_id': tournamentId,
        'team_id': teamId,
        'step': step,
        'accepted': accepted,
        'is_new_team': isNewTeam,
        'team_name': teamName,
        'description': description,
        'area': area?.toJson(),
        'contact_phone': contactPhone,
        'logo': logo == null ? null : base64Encode(logo!),
        'logo_path': logoPath,
        'created_at': createdAt?.toUtc().toIso8601String(),
        'players': [for (final p in players) p.toJson()],
        'player_photos': {
          for (final e in playerPhotos.entries) e.key: base64Encode(e.value),
        },
        'show_photos': showPhotos,
      };

  /// Null for damaged data.
  static RegistrationDraft? fromJson(Object? json) {
    if (json is! Map) return null;
    try {
      final rid = json['registration_id'];
      final tid = json['tournament_id'];
      final teamId = json['team_id'];
      final raw = json['players'];
      if (rid is! String || tid is! String || teamId is! String || raw is! List) {
        return null;
      }
      final photos = <String, Uint8List>{};
      final rawPhotos = json['player_photos'];
      if (rawPhotos is Map) {
        for (final e in rawPhotos.entries) {
          if (e.value is String) {
            photos['${e.key}'] = base64Decode(e.value as String);
          }
        }
      }
      final step = json['step'];
      return RegistrationDraft(
        registrationId: rid,
        tournamentId: tid,
        teamId: teamId,
        step: step is int && step >= 0 && step <= 4 ? step : 0,
        accepted: json['accepted'] == true,
        isNewTeam: json['is_new_team'] != false,
        teamName: json['team_name'] as String? ?? '',
        description: json['description'] as String? ?? '',
        area: AreaLocation.fromJson(json['area']),
        contactPhone: json['contact_phone'] as String? ?? '',
        logo: json['logo'] is String ? base64Decode(json['logo'] as String) : null,
        logoPath: json['logo_path'] as String?,
        createdAt: json['created_at'] is String
            ? DateTime.tryParse(json['created_at'] as String)
            : null,
        players: [
          for (final p in raw)
            if (TeamPlayer.fromJson(p) != null) TeamPlayer.fromJson(p)!,
        ],
        playerPhotos: photos,
        showPhotos: json['show_photos'] == true,
      );
    } catch (_) {
      return null;
    }
  }
}

/// One draft per tournament and person.
class RegistrationDraftStore {
  RegistrationDraftStore(this._prefs);

  final SharedPreferences _prefs;

  static String key(String userId, String tournamentId) =>
      'registration_draft_v1_${userId}_$tournamentId';

  RegistrationDraft? load(String userId, String tournamentId) {
    try {
      final raw = _prefs.getString(key(userId, tournamentId));
      return raw == null ? null : RegistrationDraft.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> save(String userId, RegistrationDraft draft) => _prefs.setString(
        key(userId, draft.tournamentId),
        jsonEncode(draft.toJson()),
      );

  Future<void> delete(String userId, String tournamentId) =>
      _prefs.remove(key(userId, tournamentId));
}

final registrationDraftStoreProvider = Provider<RegistrationDraftStore>(
  (ref) => RegistrationDraftStore(ref.watch(sharedPreferencesProvider)),
);

/// The wizard state of one tournament. Every change is saved.
class RegistrationDraftNotifier
    extends FamilyNotifier<RegistrationDraft, String> {
  String get _userId => ref.read(currentUserProvider)?.id ?? '';

  RegistrationDraft _fresh() => RegistrationDraft(
        registrationId: newUuid(),
        tournamentId: arg,
        teamId: newUuid(),
        contactPhone: ref.read(currentUserProvider)?.phone ?? '',
      );

  @override
  RegistrationDraft build(String arg) =>
      ref.read(registrationDraftStoreProvider).load(_userId, arg) ?? _fresh();

  void _set(RegistrationDraft d) {
    state = d;
    ref.read(registrationDraftStoreProvider).save(_userId, d);
  }

  void setStep(int step) => _set(state.copyWith(step: step));

  void setAccepted(bool v) => _set(state.copyWith(accepted: v));

  /// Uses a saved team (its details, players and pictures).
  void chooseTeam(TeamBundle b) {
    final images = ref.read(teamImageStoreProvider);
    final t = b.team;
    _set(state.copyWith(
      teamId: t.id,
      isNewTeam: false,
      teamName: t.name,
      description: t.description ?? '',
      area: t.area,
      contactPhone: t.contactPhone ?? state.contactPhone,
      logo: images.get(TeamImageKeys.logo(t.id)),
      logoPath: t.logoPath,
      createdAt: t.createdAt,
      players: b.players,
      playerPhotos: {
        for (final p in b.players)
          if (p.photoPath != null && images.get(TeamImageKeys.player(p.id)) != null)
            p.id: images.get(TeamImageKeys.player(p.id))!,
      },
    ));
  }

  void startNewTeam() => _set(state.copyWith(
        teamId: newUuid(),
        isNewTeam: true,
        teamName: '',
        description: '',
        area: null,
        logo: null,
        logoPath: null,
        createdAt: null,
        players: const [],
        playerPhotos: const {},
      ));

  void setTeamFields({
    required String name,
    required String description,
    required AreaLocation? area,
    required String phone,
    required Uint8List? logo,
  }) =>
      _set(state.copyWith(
        teamName: name,
        description: description,
        area: area,
        contactPhone: phone,
        logo: logo,
      ));

  void setPlayers(List<TeamPlayer> players, Map<String, Uint8List> photos) =>
      _set(state.copyWith(players: players, playerPhotos: photos));

  void setShowPhotos(bool v) => _set(state.copyWith(showPhotos: v));

  /// After a successful submit.
  Future<void> clear() async {
    await ref.read(registrationDraftStoreProvider).delete(_userId, arg);
    state = _fresh();
  }
}

final registrationDraftProvider = NotifierProvider.family<
    RegistrationDraftNotifier, RegistrationDraft, String>(
  RegistrationDraftNotifier.new,
);
