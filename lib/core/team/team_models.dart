import 'dart:convert';
import 'dart:typed_data';

import '../location/area_location.dart';

enum TeamSport {
  football('football'),
  cricket('cricket');

  const TeamSport(this.code);

  final String code;

  static TeamSport? tryFromCode(String? code) {
    for (final s in TeamSport.values) {
      if (s.code == code) return s;
    }
    return null;
  }
}

/// Fixed position codes per sport.
class Positions {
  const Positions._();

  static const List<String> football = ['GK', 'DF', 'MF', 'FW'];
  static const List<String> cricket = ['BAT', 'BOWL', 'ALL', 'WK'];

  static List<String> forSport(TeamSport s) =>
      s == TeamSport.football ? football : cricket;

  static bool isValid(TeamSport s, String? code) =>
      code != null && forSport(s).contains(code);
}

const Object _keep = Object();

String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;

DateTime? _time(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toUtc() : null;

String? _text(Object? v) => v?.toString();

bool _sameJson(Object? a, Object? b) => jsonEncode(a) == jsonEncode(b);

/// One name on a team list. Players have no account.
class TeamPlayer {
  const TeamPlayer({
    required this.id,
    required this.fullName,
    required this.jerseyNumber,
    required this.position,
    this.photoPath,
    this.isCaptain = false,
    this.sortOrder = 0,
  });

  final String id;
  final String fullName;
  final int jerseyNumber;
  final String position;
  final String? photoPath;
  final bool isCaptain;
  final int sortOrder;

  TeamPlayer copyWith({
    String? fullName,
    int? jerseyNumber,
    String? position,
    Object? photoPath = _keep,
    bool? isCaptain,
    int? sortOrder,
  }) =>
      TeamPlayer(
        id: id,
        fullName: fullName ?? this.fullName,
        jerseyNumber: jerseyNumber ?? this.jerseyNumber,
        position: position ?? this.position,
        photoPath:
            identical(photoPath, _keep) ? this.photoPath : photoPath as String?,
        isCaptain: isCaptain ?? this.isCaptain,
        sortOrder: sortOrder ?? this.sortOrder,
      );

  /// Same keys as the SQL tables (also used for the RPC payload).
  Map<String, dynamic> toJson() => {
        'id': id,
        'full_name': fullName,
        'jersey_number': jerseyNumber,
        'position': position,
        'photo_path': photoPath,
        'is_captain': isCaptain,
        'sort_order': sortOrder,
      };

  static TeamPlayer? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = _str(json['id']);
    final name = _str(json['full_name']);
    final jersey = json['jersey_number'];
    final position = _str(json['position']);
    if (id == null || name == null || jersey is! int || position == null) {
      return null;
    }
    final order = json['sort_order'];
    return TeamPlayer(
      id: id,
      fullName: name,
      jerseyNumber: jersey,
      position: position,
      photoPath: _str(json['photo_path']),
      isCaptain: json['is_captain'] == true,
      sortOrder: order is int ? order : 0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TeamPlayer && _sameJson(other.toJson(), toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

/// A saved team of one person.
class Team {
  const Team({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.sport,
    required this.createdAt,
    required this.updatedAt,
    this.logoPath,
    this.description,
    this.area,
    this.contactPhone,
  });

  final String id;
  final String ownerId;
  final String name;
  final TeamSport sport;
  final String? logoPath;
  final String? description;
  final AreaLocation? area;
  final String? contactPhone;
  final DateTime createdAt;
  final DateTime updatedAt;

  Team copyWith({
    String? name,
    TeamSport? sport,
    Object? logoPath = _keep,
    Object? description = _keep,
    Object? area = _keep,
    Object? contactPhone = _keep,
    DateTime? updatedAt,
  }) =>
      Team(
        id: id,
        ownerId: ownerId,
        name: name ?? this.name,
        sport: sport ?? this.sport,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        logoPath:
            identical(logoPath, _keep) ? this.logoPath : logoPath as String?,
        description: identical(description, _keep)
            ? this.description
            : description as String?,
        area: identical(area, _keep) ? this.area : area as AreaLocation?,
        contactPhone: identical(contactPhone, _keep)
            ? this.contactPhone
            : contactPhone as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'owner_id': ownerId,
        'name': name,
        'sport': sport.code,
        'logo_path': logoPath,
        'description': description,
        'area': area?.toJson(),
        'contact_phone': contactPhone,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  /// What the SQL function upsert_team reads.
  Map<String, dynamic> toRpcJson() => {
        'id': id,
        'name': name,
        'sport': sport.code,
        'logo_path': logoPath,
        'description': description,
        'area': area?.toJson(),
        'contact_phone': contactPhone,
        'division': _text(area?.division),
        'district_code': _text(area?.district),
      };

  static Team? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = _str(json['id']);
    final owner = _str(json['owner_id']);
    final name = _str(json['name']);
    final sport = TeamSport.tryFromCode(_str(json['sport']));
    final created = _time(json['created_at']);
    final updated = _time(json['updated_at']);
    if (id == null ||
        owner == null ||
        name == null ||
        sport == null ||
        created == null ||
        updated == null) {
      return null;
    }
    return Team(
      id: id,
      ownerId: owner,
      name: name,
      sport: sport,
      logoPath: _str(json['logo_path']),
      description: _str(json['description']),
      area: AreaLocation.fromJson(json['area']),
      contactPhone: _str(json['contact_phone']),
      createdAt: created,
      updatedAt: updated,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Team && _sameJson(other.toJson(), toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

/// A team with its saved player list.
class TeamBundle {
  const TeamBundle(this.team, this.players);

  final Team team;
  final List<TeamPlayer> players;

  Map<String, dynamic> toJson() => {
        'team': team.toJson(),
        'players': [for (final p in players) p.toJson()],
      };

  static TeamBundle? fromJson(Object? json) {
    if (json is! Map) return null;
    final team = Team.fromJson(json['team']);
    final raw = json['players'];
    if (team == null || raw is! List) return null;
    return TeamBundle(team, [
      for (final p in raw)
        if (TeamPlayer.fromJson(p) != null) TeamPlayer.fromJson(p)!,
    ]);
  }
}

/// New pictures that come with a save (not stored in the JSON).
class TeamImages {
  const TeamImages({this.logo, this.playerPhotos = const {}});

  const TeamImages.none()
      : logo = null,
        playerPhotos = const {};

  final Uint8List? logo;

  /// Player id -> picture bytes.
  final Map<String, Uint8List> playerPhotos;

  bool get isEmpty => logo == null && playerPhotos.isEmpty;
}

/// Keys of pictures kept on the phone.
class TeamImageKeys {
  const TeamImageKeys._();

  static String logo(String teamId) => 'logo_$teamId';

  static String player(String playerId) => 'player_$playerId';
}
