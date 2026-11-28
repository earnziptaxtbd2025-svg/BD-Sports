import 'search_filters.dart';
import 'search_models.dart';
import 'search_text.dart';

/// Same rules as the SQL functions, for data saved on the phone.
class SearchMatcher {
  const SearchMatcher._();

  /// Statuses that people may find (no draft, pending or cancelled).
  static const Set<String> searchableStatuses = {
    'published',
    'registration_open',
    'registration_closed',
    'ongoing',
    'completed',
  };

  static bool _location(
    Map<LocationLevel, String> ids,
    LocationFilter filter,
  ) {
    for (final level in LocationLevel.values) {
      final wanted = filter[level];
      if (wanted != null && ids[level] != wanted.id) return false;
    }
    return true;
  }

  static bool _hasPrize(TournamentSearchItem t) =>
      (t.prizeTotal ?? 0) > 0 || (t.prizeInfo?.isNotEmpty ?? false);

  static int tournamentRank(TournamentSearchItem t, String query) =>
      SearchText.rank(
        query,
        name: t.name,
        others: [t.villageName, t.groundName, t.areaName],
      );

  static bool matchesTournament(
    TournamentSearchItem t,
    String query,
    SearchFilters f,
  ) {
    if (!searchableStatuses.contains(t.statusCode)) return false;
    if (query.isNotEmpty && tournamentRank(t, query) == SearchText.noMatch) {
      return false;
    }
    if (f.sports.isNotEmpty && !f.sports.any((s) => s.code == t.sport)) {
      return false;
    }
    if (f.statuses.isNotEmpty &&
        !f.statuses.any((g) => g.statusCodes.contains(t.statusCode))) {
      return false;
    }
    final fee = t.entryFee;
    if (f.fee == FeeFilter.free && !(fee != null && fee == 0)) return false;
    if (f.fee == FeeFilter.paid && !(fee != null && fee > 0)) return false;
    if (f.formats.isNotEmpty && !f.formats.any((x) => x.code == t.format)) {
      return false;
    }
    if (f.prize == PrizeFilter.available && !_hasPrize(t)) return false;
    if (f.prize == PrizeFilter.notSpecified && _hasPrize(t)) return false;
    final prize = t.prizeTotal;
    if (f.minPrize != null && !(prize != null && prize >= f.minPrize!)) {
      return false;
    }
    if (f.maxPrize != null && !(prize != null && prize <= f.maxPrize!)) {
      return false;
    }
    final from = f.startDate;
    final to = f.endDate;
    if (from != null || to != null) {
      final start = t.startDate ?? t.endDate;
      final end = t.endDate ?? t.startDate;
      if (start == null || end == null) return false;
      if (from != null && end.isBefore(from)) return false;
      if (to != null && start.isAfter(to)) return false;
    }
    return _location(t.locationIds, f.location);
  }

  /// Filtered and ranked: best match first, then newest date, then id.
  static List<TournamentSearchItem> tournaments(
    List<TournamentSearchItem> items,
    String query,
    SearchFilters filters,
  ) {
    final seen = <String>{};
    final hits = [
      for (final t in items)
        if (seen.add(t.id) && matchesTournament(t, query, filters)) t,
    ];
    hits.sort((a, b) {
      final r = tournamentRank(a, query).compareTo(tournamentRank(b, query));
      if (r != 0) return r;
      final da = a.startDate ?? a.endDate;
      final db = b.startDate ?? b.endDate;
      if (da != null && db != null) {
        final d = db.compareTo(da);
        if (d != 0) return d;
      } else if (da != null) {
        return -1;
      } else if (db != null) {
        return 1;
      }
      return a.id.compareTo(b.id);
    });
    return hits;
  }

  static int teamRank(TeamSearchItem t, String query) => SearchText.rank(
        query,
        name: t.name,
        others: [t.villageName, t.areaName],
      );

  static List<TeamSearchItem> teams(
    List<TeamSearchItem> items,
    String query,
    SearchFilters f,
  ) {
    final seen = <String>{};
    final hits = [
      for (final t in items)
        if (seen.add(t.id) &&
            (query.isEmpty ||
                teamRank(t, query) != SearchText.noMatch) &&
            (f.sports.isEmpty || f.sports.any((s) => s.code == t.sport)) &&
            _location(t.locationIds, f.location))
          t,
    ];
    hits.sort((a, b) {
      final r = teamRank(a, query).compareTo(teamRank(b, query));
      if (r != 0) return r;
      final n = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      return n != 0 ? n : a.id.compareTo(b.id);
    });
    return hits;
  }
}
