import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../location/area_location.dart';
import 'registration_models.dart';
import 'team_image_store.dart';
import 'team_models.dart';

List<T> _decode<T>(List<String>? raw, T? Function(Object?) parse) {
  final out = <T>[];
  if (raw == null) return out;
  for (final line in raw) {
    try {
      final v = parse(jsonDecode(line));
      if (v != null) out.add(v);
    } catch (_) {
      // Skip a damaged line.
    }
  }
  return out;
}

Map<String, dynamic> publicToJson(PublicTeamView v) => {
      'team_id': v.teamId,
      'registration_id': v.registrationId,
      'tournament_id': v.tournamentId,
      'name': v.name,
      'logo_path': v.logoPath,
      'area': v.area?.toJson(),
      'description': v.description,
      'captain_name': v.captainName,
      'players': [
        for (final p in v.players)
          {
            'id': p.id,
            'full_name': p.fullName,
            'jersey_number': p.jerseyNumber,
            'position': p.position,
            'is_captain': p.isCaptain,
            'photo_path': p.photoPath,
          },
      ],
    };

PublicTeamView? publicFromJson(Object? json) {
  if (json is! Map) return null;
  final teamId = json['team_id'];
  final name = json['name'];
  final raw = json['players'];
  if (teamId is! String || name is! String || raw is! List) return null;
  final players = <PublicPlayer>[];
  for (final p in raw) {
    if (p is! Map) continue;
    final id = p['id'];
    final fullName = p['full_name'];
    final jersey = p['jersey_number'];
    final position = p['position'];
    if (id is! String ||
        fullName is! String ||
        jersey is! int ||
        position is! String) {
      continue;
    }
    players.add(
      PublicPlayer(
        id: id,
        fullName: fullName,
        jerseyNumber: jersey,
        position: position,
        isCaptain: p['is_captain'] == true,
        photoPath: p['photo_path'] as String?,
      ),
    );
  }
  return PublicTeamView(
    teamId: teamId,
    registrationId: json['registration_id'] as String?,
    tournamentId: json['tournament_id'] as String?,
    name: name,
    logoPath: json['logo_path'] as String?,
    area: AreaLocation.fromJson(json['area']),
    description: json['description'] as String?,
    captainName: json['captain_name'] as String?,
    players: players,
  );
}

/// Teams, registrations and history kept on the phone.
class LocalRegistrationStore {
  LocalRegistrationStore(this._prefs, this.images);

  final SharedPreferences _prefs;
  final TeamImageStore images;

  static String _teamsKey(String user) => 'teams_v1_$user';
  static const String _regsKey = 'registrations_v1';
  static const String _eventsKey = 'registration_events_v1';
  static String _approvedKey(String t) => 'approved_teams_v1_$t';

  List<TeamBundle> teams(String userId) =>
      _decode(_prefs.getStringList(_teamsKey(userId)), TeamBundle.fromJson);

  Future<void> saveTeams(String userId, List<TeamBundle> list) =>
      _prefs.setStringList(_teamsKey(userId), [
        for (final b in list) jsonEncode(b.toJson()),
      ]);

  List<Registration> registrations() =>
      _decode(_prefs.getStringList(_regsKey), Registration.fromJson);

  Future<void> saveRegistrations(List<Registration> list) =>
      _prefs.setStringList(_regsKey, [
        for (final r in list) jsonEncode(r.toJson()),
      ]);

  List<RegistrationEvent> events() =>
      _decode(_prefs.getStringList(_eventsKey), RegistrationEvent.fromJson);

  Future<void> saveEvents(List<RegistrationEvent> list) {
    // Keep the newest 500 lines.
    final keep = list.length > 500 ? list.sublist(list.length - 500) : list;
    return _prefs.setStringList(_eventsKey, [
      for (final e in keep) jsonEncode(e.toJson()),
    ]);
  }

  List<PublicTeamView> cachedApproved(String tournamentId) => _decode(
        _prefs.getStringList(_approvedKey(tournamentId)),
        publicFromJson,
      );

  Future<void> saveApproved(String tournamentId, List<PublicTeamView> list) =>
      _prefs.setStringList(_approvedKey(tournamentId), [
        for (final v in list) jsonEncode(publicToJson(v)),
      ]);
}
