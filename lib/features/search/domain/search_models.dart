import 'search_filters.dart';

abstract interface class SearchItem {
  String get id;
}

String? _text(Object? v) {
  if (v is! String) return null;
  final t = v.trim();
  return t.isEmpty ? null : t;
}

num? _number(Object? v) {
  if (v is num) return v;
  if (v is String) return num.tryParse(v);
  return null;
}

DateTime? _date(Object? v) {
  if (v is! String) return null;
  final d = DateTime.tryParse(v);
  if (d == null) return null;
  final l = d.toLocal();
  return DateTime(l.year, l.month, l.day);
}

Map<LocationLevel, String> _ids(Map<dynamic, dynamic> json) => {
      for (final level in LocationLevel.values)
        if (_text(json['${level.name}_id']) != null)
          level: _text(json['${level.name}_id'])!,
    };

/// Public fields of a tournament that the search needs.
class TournamentSearchItem implements SearchItem {
  const TournamentSearchItem({
    required this.id,
    required this.name,
    required this.statusCode,
    this.sport,
    this.format,
    this.entryFee,
    this.prizeTotal,
    this.prizeInfo,
    this.startDate,
    this.endDate,
    this.posterUrl,
    this.villageName,
    this.groundName,
    this.areaName,
    this.locationIds = const <LocationLevel, String>{},
  });

  @override
  final String id;
  final String name;
  final String statusCode;
  final String? sport;
  final String? format;
  final num? entryFee;
  final num? prizeTotal;
  final String? prizeInfo;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? posterUrl;
  final String? villageName;
  final String? groundName;
  final String? areaName;
  final Map<LocationLevel, String> locationIds;

  /// Returns null when the row is damaged (no id or no name).
  static TournamentSearchItem? tryParse(Object? json) {
    if (json is! Map) return null;
    final id = _text(json['id']);
    final name = _text(json['name']);
    if (id == null || name == null) return null;
    return TournamentSearchItem(
      id: id,
      name: name,
      statusCode: _text(json['status']) ?? '',
      sport: _text(json['sport'])?.toLowerCase(),
      format: _text(json['format']),
      entryFee: _number(json['entry_fee']),
      prizeTotal: _number(json['prize_total']),
      prizeInfo: _text(json['prize_info']),
      startDate: _date(json['start_date']),
      endDate: _date(json['end_date']),
      posterUrl: _text(json['poster_url']),
      villageName: _text(json['village_name']),
      groundName: _text(json['ground_name']),
      areaName: _text(json['area_name']),
      locationIds: _ids(json),
    );
  }
}

/// Public fields of a team that the search needs.
class TeamSearchItem implements SearchItem {
  const TeamSearchItem({
    required this.id,
    required this.name,
    this.sport,
    this.logoUrl,
    this.villageName,
    this.areaName,
    this.locationIds = const <LocationLevel, String>{},
  });

  @override
  final String id;
  final String name;
  final String? sport;
  final String? logoUrl;
  final String? villageName;
  final String? areaName;
  final Map<LocationLevel, String> locationIds;

  static TeamSearchItem? tryParse(Object? json) {
    if (json is! Map) return null;
    final id = _text(json['id']);
    final name = _text(json['name']);
    if (id == null || name == null) return null;
    return TeamSearchItem(
      id: id,
      name: name,
      sport: _text(json['sport'])?.toLowerCase(),
      logoUrl: _text(json['logo_url']),
      villageName: _text(json['village_name']),
      areaName: _text(json['area_name']),
      locationIds: _ids(json),
    );
  }
}

/// One page of results.
class SearchPageResult<T extends SearchItem> {
  const SearchPageResult({
    required this.items,
    required this.hasMore,
    this.fromCache = false,
  });

  final List<T> items;
  final bool hasMore;

  /// True when the results come from data saved on the phone.
  final bool fromCache;
}
