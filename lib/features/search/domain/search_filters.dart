/// What the user is searching for.
enum SearchCategory { tournaments, teams }

enum SearchSport {
  football('football'),
  cricket('cricket');

  const SearchSport(this.code);

  /// Sport identifier used in the database.
  final String code;
}

/// Three groups shown to the user. They map to the Step 1.4 status codes.
enum StatusGroup {
  upcoming(['published', 'registration_open', 'registration_closed']),
  ongoing(['ongoing']),
  completed(['completed']);

  const StatusGroup(this.statusCodes);

  final List<String> statusCodes;
}

enum FeeFilter { all, free, paid }

enum PrizeFilter { any, available, notSpecified }

enum TournamentFormat {
  knockout('knockout'),
  league('league'),
  groupStage('group_stage'),
  groupKnockout('group_knockout'),
  doubleElimination('double_elimination'),
  other('other');

  const TournamentFormat(this.code);

  final String code;
}

enum LocationLevel {
  division,
  district,
  upazila,
  union,
  village;

  LocationLevel? get parent => index == 0 ? null : values[index - 1];
}

/// One place in the location tree (Step 1.2).
class LocationOption {
  const LocationOption({
    required this.id,
    required this.nameBn,
    required this.nameEn,
  });

  final String id;
  final String nameBn;
  final String nameEn;

  String label({required bool bangla}) {
    if (bangla && nameBn.isNotEmpty) return nameBn;
    return nameEn.isNotEmpty ? nameEn : nameBn;
  }

  @override
  bool operator ==(Object other) => other is LocationOption && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Selected path: division > district > upazila > union > village.
class LocationFilter {
  const LocationFilter([this._selected = const <LocationLevel, LocationOption>{}]);

  final Map<LocationLevel, LocationOption> _selected;

  LocationOption? operator [](LocationLevel level) => _selected[level];

  bool get isEmpty => _selected.isEmpty;

  LocationLevel? get deepest {
    for (final level in LocationLevel.values.reversed) {
      if (_selected.containsKey(level)) return level;
    }
    return null;
  }

  /// Choosing a level removes every deeper level.
  LocationFilter select(LocationLevel level, LocationOption option) {
    final next = <LocationLevel, LocationOption>{
      for (final e in _selected.entries)
        if (e.key.index < level.index) e.key: e.value,
      level: option,
    };
    return LocationFilter(next);
  }

  /// Removes this level and every deeper level.
  LocationFilter clearFrom(LocationLevel level) => LocationFilter({
        for (final e in _selected.entries)
          if (e.key.index < level.index) e.key: e.value,
      });

  String get signature =>
      LocationLevel.values.map((l) => _selected[l]?.id ?? '').join('/');
}

enum FilterKind {
  sport,
  status,
  fee,
  format,
  prize,
  minPrize,
  maxPrize,
  startDate,
  endDate,
  location,
}

/// One removable chip.
class FilterToken {
  const FilterToken(this.kind, [this.value]);

  final FilterKind kind;
  final Object? value;

  @override
  bool operator ==(Object other) =>
      other is FilterToken && other.kind == kind && other.value == value;

  @override
  int get hashCode => Object.hash(kind, value);
}

enum FilterIssue { dateRange, prizeRange, prizeConflict }

/// All filters. Immutable. Dates are date-only (local).
class SearchFilters {
  const SearchFilters({
    this.sports = const <SearchSport>{},
    this.statuses = const <StatusGroup>{},
    this.fee = FeeFilter.all,
    this.formats = const <TournamentFormat>{},
    this.prize = PrizeFilter.any,
    this.minPrize,
    this.maxPrize,
    this.startDate,
    this.endDate,
    this.location = const LocationFilter(),
  });

  static const Object _keep = Object();

  final Set<SearchSport> sports;
  final Set<StatusGroup> statuses;
  final FeeFilter fee;
  final Set<TournamentFormat> formats;
  final PrizeFilter prize;
  final int? minPrize;
  final int? maxPrize;
  final DateTime? startDate;
  final DateTime? endDate;
  final LocationFilter location;

  SearchFilters copyWith({
    Set<SearchSport>? sports,
    Set<StatusGroup>? statuses,
    FeeFilter? fee,
    Set<TournamentFormat>? formats,
    PrizeFilter? prize,
    Object? minPrize = _keep,
    Object? maxPrize = _keep,
    Object? startDate = _keep,
    Object? endDate = _keep,
    LocationFilter? location,
  }) {
    return SearchFilters(
      sports: sports ?? this.sports,
      statuses: statuses ?? this.statuses,
      fee: fee ?? this.fee,
      formats: formats ?? this.formats,
      prize: prize ?? this.prize,
      minPrize: identical(minPrize, _keep) ? this.minPrize : minPrize as int?,
      maxPrize: identical(maxPrize, _keep) ? this.maxPrize : maxPrize as int?,
      startDate:
          identical(startDate, _keep) ? this.startDate : startDate as DateTime?,
      endDate: identical(endDate, _keep) ? this.endDate : endDate as DateTime?,
      location: location ?? this.location,
    );
  }

  /// Chips for the filters that apply to this category.
  List<FilterToken> tokens(SearchCategory category) {
    final out = <FilterToken>[
      for (final s in SearchSport.values)
        if (sports.contains(s)) FilterToken(FilterKind.sport, s),
    ];
    if (category == SearchCategory.tournaments) {
      for (final g in StatusGroup.values) {
        if (statuses.contains(g)) out.add(FilterToken(FilterKind.status, g));
      }
      if (fee != FeeFilter.all) out.add(FilterToken(FilterKind.fee, fee));
      for (final f in TournamentFormat.values) {
        if (formats.contains(f)) out.add(FilterToken(FilterKind.format, f));
      }
      if (prize != PrizeFilter.any) {
        out.add(FilterToken(FilterKind.prize, prize));
      }
      if (minPrize != null) out.add(const FilterToken(FilterKind.minPrize));
      if (maxPrize != null) out.add(const FilterToken(FilterKind.maxPrize));
      if (startDate != null) out.add(const FilterToken(FilterKind.startDate));
      if (endDate != null) out.add(const FilterToken(FilterKind.endDate));
    }
    final deepest = location.deepest;
    if (deepest != null) out.add(FilterToken(FilterKind.location, deepest));
    return out;
  }

  int activeCount(SearchCategory category) => tokens(category).length;

  SearchFilters remove(FilterToken t) {
    switch (t.kind) {
      case FilterKind.sport:
        return copyWith(sports: {...sports}..remove(t.value));
      case FilterKind.status:
        return copyWith(statuses: {...statuses}..remove(t.value));
      case FilterKind.fee:
        return copyWith(fee: FeeFilter.all);
      case FilterKind.format:
        return copyWith(formats: {...formats}..remove(t.value));
      case FilterKind.prize:
        return copyWith(prize: PrizeFilter.any);
      case FilterKind.minPrize:
        return copyWith(minPrize: null);
      case FilterKind.maxPrize:
        return copyWith(maxPrize: null);
      case FilterKind.startDate:
        return copyWith(startDate: null);
      case FilterKind.endDate:
        return copyWith(endDate: null);
      case FilterKind.location:
        return copyWith(location: location.clearFrom(t.value as LocationLevel));
    }
  }

  /// Null when the filters can be applied.
  FilterIssue? validate(SearchCategory category) {
    if (category == SearchCategory.teams) return null;
    final s = startDate;
    final e = endDate;
    if (s != null && e != null && e.isBefore(s)) return FilterIssue.dateRange;
    final lo = minPrize;
    final hi = maxPrize;
    if (lo != null && hi != null && lo > hi) return FilterIssue.prizeRange;
    if (prize == PrizeFilter.notSpecified && (lo != null || hi != null)) {
      return FilterIssue.prizeConflict;
    }
    return null;
  }

  /// Stable text that changes when a relevant filter changes.
  String signature(SearchCategory category) {
    final b = StringBuffer()
      ..write(sports.map((e) => e.code).toList()..sort())
      ..write('|');
    if (category == SearchCategory.tournaments) {
      b
        ..write(statuses.map((e) => e.name).toList()..sort())
        ..write('|${fee.name}|')
        ..write(formats.map((e) => e.code).toList()..sort())
        ..write('|${prize.name}|$minPrize|$maxPrize|')
        ..write('${startDate?.toIso8601String()}|${endDate?.toIso8601String()}|');
    }
    b.write(location.signature);
    return b.toString();
  }
}
