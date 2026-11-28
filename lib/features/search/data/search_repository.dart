import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/search_filters.dart';
import '../domain/search_matcher.dart';
import '../domain/search_models.dart';

/// What the user asked for. [limit] is the page size.
class SearchRequest {
  const SearchRequest({
    required this.query,
    required this.filters,
    required this.offset,
    required this.limit,
  });

  final String query;
  final SearchFilters filters;
  final int offset;
  final int limit;
}

enum SearchFailureKind { network, server }

class SearchException implements Exception {
  const SearchException(this.kind);

  final SearchFailureKind kind;

  @override
  String toString() => 'SearchException(${kind.name})';
}

abstract interface class SearchRepository {
  Future<SearchPageResult<TournamentSearchItem>> searchTournaments(
    SearchRequest request,
  );

  Future<SearchPageResult<TeamSearchItem>> searchTeams(SearchRequest request);
}

/// Server side search through the SQL functions of 0004_search.sql.
/// The server (and its row level security) decides what can be seen.
class SupabaseSearchRepository implements SearchRepository {
  SupabaseSearchRepository(this._client);

  static const Duration _timeout = Duration(seconds: 12);

  final SupabaseClient _client;

  Map<String, dynamic> _common(SearchRequest r) {
    final f = r.filters;
    return <String, dynamic>{
      'p_query': r.query.isEmpty ? null : r.query,
      'p_sports': f.sports.isEmpty ? null : f.sports.map((e) => e.code).toList(),
      'p_division_id': f.location[LocationLevel.division]?.id,
      'p_district_id': f.location[LocationLevel.district]?.id,
      'p_upazila_id': f.location[LocationLevel.upazila]?.id,
      'p_union_id': f.location[LocationLevel.union]?.id,
      'p_village_id': f.location[LocationLevel.village]?.id,
      // One extra row tells us whether there is a next page.
      'p_limit': r.limit + 1,
      'p_offset': r.offset,
    };
  }

  String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Future<List<Object?>> _call(String fn, Map<String, dynamic> params) async {
    try {
      final raw = await _client.rpc(fn, params: params).timeout(_timeout);
      if (raw is! List) throw const FormatException('Unexpected response');
      return raw.cast<Object?>();
    } on SearchException {
      rethrow;
    } on PostgrestException {
      throw const SearchException(SearchFailureKind.server);
    } on AuthException {
      throw const SearchException(SearchFailureKind.server);
    } on FormatException {
      throw const SearchException(SearchFailureKind.server);
    } on TypeError {
      throw const SearchException(SearchFailureKind.server);
    } catch (_) {
      // Timeout, no internet, DNS and similar problems.
      throw const SearchException(SearchFailureKind.network);
    }
  }

  SearchPageResult<T> _page<T extends SearchItem>(
    List<Object?> rows,
    int limit,
    T? Function(Object?) parse,
  ) {
    final hasMore = rows.length > limit;
    final items = <T>[
      for (final row in rows.take(limit))
        if (parse(row) != null) parse(row)!,
    ];
    return SearchPageResult<T>(items: items, hasMore: hasMore);
  }

  @override
  Future<SearchPageResult<TournamentSearchItem>> searchTournaments(
    SearchRequest request,
  ) async {
    final f = request.filters;
    final params = _common(request)
      ..addAll(<String, dynamic>{
        'p_statuses': f.statuses.isEmpty
            ? null
            : [for (final g in f.statuses) ...g.statusCodes],
        'p_fee': f.fee.name,
        'p_formats':
            f.formats.isEmpty ? null : f.formats.map((e) => e.code).toList(),
        'p_prize': switch (f.prize) {
          PrizeFilter.any => 'any',
          PrizeFilter.available => 'available',
          PrizeFilter.notSpecified => 'none',
        },
        'p_min_prize': f.minPrize,
        'p_max_prize': f.maxPrize,
        'p_start': f.startDate == null ? null : _date(f.startDate!),
        'p_end': f.endDate == null ? null : _date(f.endDate!),
      });
    final rows = await _call('search_tournaments', params);
    return _page(rows, request.limit, TournamentSearchItem.tryParse);
  }

  @override
  Future<SearchPageResult<TeamSearchItem>> searchTeams(
    SearchRequest request,
  ) async {
    final rows = await _call('search_teams', _common(request));
    return _page(rows, request.limit, TeamSearchItem.tryParse);
  }
}

/// Records saved on the phone. The project's cache layer implements this.
abstract interface class LocalSearchSource {
  Future<List<TournamentSearchItem>> tournaments();

  Future<List<TeamSearchItem>> teams();
}

/// Used until a real cache exists: it has no data.
class EmptyLocalSearchSource implements LocalSearchSource {
  const EmptyLocalSearchSource();

  @override
  Future<List<TournamentSearchItem>> tournaments() async =>
      const <TournamentSearchItem>[];

  @override
  Future<List<TeamSearchItem>> teams() async => const <TeamSearchItem>[];
}

class _TournamentJob {
  const _TournamentJob(this.items, this.query, this.filters);

  final List<TournamentSearchItem> items;
  final String query;
  final SearchFilters filters;
}

class _TeamJob {
  const _TeamJob(this.items, this.query, this.filters);

  final List<TeamSearchItem> items;
  final String query;
  final SearchFilters filters;
}

List<TournamentSearchItem> _runTournaments(_TournamentJob j) =>
    SearchMatcher.tournaments(j.items, j.query, j.filters);

List<TeamSearchItem> _runTeams(_TeamJob j) =>
    SearchMatcher.teams(j.items, j.query, j.filters);

/// Searches only what is saved on the phone. Results are marked fromCache.
class LocalSearchRepository implements SearchRepository {
  LocalSearchRepository(this._source);

  /// Bigger lists are filtered in a background isolate.
  static const int isolateThreshold = 400;

  final LocalSearchSource _source;

  SearchPageResult<T> _slice<T extends SearchItem>(
    List<T> all,
    SearchRequest r,
  ) {
    final start = r.offset.clamp(0, all.length);
    final end = (start + r.limit).clamp(0, all.length);
    return SearchPageResult<T>(
      items: all.sublist(start, end),
      hasMore: end < all.length,
      fromCache: true,
    );
  }

  @override
  Future<SearchPageResult<TournamentSearchItem>> searchTournaments(
    SearchRequest request,
  ) async {
    final items = await _source.tournaments();
    final job = _TournamentJob(items, request.query, request.filters);
    final hits = items.length > isolateThreshold
        ? await compute(_runTournaments, job)
        : _runTournaments(job);
    return _slice(hits, request);
  }

  @override
  Future<SearchPageResult<TeamSearchItem>> searchTeams(
    SearchRequest request,
  ) async {
    final items = await _source.teams();
    final job = _TeamJob(items, request.query, request.filters);
    final hits = items.length > isolateThreshold
        ? await compute(_runTeams, job)
        : _runTeams(job);
    return _slice(hits, request);
  }
}

/// Server first. When the network fails it falls back to the phone's data.
/// Server errors are NOT hidden: they reach the user as an error.
class CompositeSearchRepository implements SearchRepository {
  CompositeSearchRepository({
    required SearchRepository remote,
    required SearchRepository local,
  })  : _remote = remote,
        _local = local;

  final SearchRepository _remote;
  final SearchRepository _local;

  Future<SearchPageResult<T>> _guard<T extends SearchItem>(
    Future<SearchPageResult<T>> Function() remote,
    Future<SearchPageResult<T>> Function() local,
  ) async {
    try {
      return await remote();
    } on SearchException catch (e) {
      if (e.kind == SearchFailureKind.network) return local();
      rethrow;
    }
  }

  @override
  Future<SearchPageResult<TournamentSearchItem>> searchTournaments(
    SearchRequest request,
  ) =>
      _guard(
        () => _remote.searchTournaments(request),
        () => _local.searchTournaments(request),
      );

  @override
  Future<SearchPageResult<TeamSearchItem>> searchTeams(
    SearchRequest request,
  ) =>
      _guard(
        () => _remote.searchTeams(request),
        () => _local.searchTeams(request),
      );
}
