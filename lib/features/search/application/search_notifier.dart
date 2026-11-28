import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/search_repository.dart';
import '../domain/search_filters.dart';
import '../domain/search_models.dart';
import '../domain/search_text.dart';
import 'search_providers.dart';
import 'search_state.dart';

final searchProvider = NotifierProvider<SearchNotifier, SearchState>(
  SearchNotifier.new,
);

/// Search logic. No widgets here.
class SearchNotifier extends Notifier<SearchState> {
  static const int pageSize = 20;

  Timer? _timer;
  bool _disposed = false;
  final Map<SearchCategory, int> _seq = {
    SearchCategory.tournaments: 0,
    SearchCategory.teams: 0,
  };

  @override
  SearchState build() {
    ref.onDispose(() {
      _disposed = true;
      _timer?.cancel();
    });
    return SearchState.initial();
  }

  // ---- public actions ----------------------------------------------------

  /// Called on every key press. The search itself waits for the debounce.
  void setQuery(String raw) {
    final q = SearchText.normalize(raw);
    if (q == state.query) return;
    state = state.copyWith(query: q);
    _timer?.cancel();
    final c = state.category;
    if (!_hasCriteria(c)) {
      _reset(c);
      return;
    }
    _timer = Timer(ref.read(searchDebounceProvider), () => _search(c));
  }

  /// Keyboard "search" button: search now.
  void submit() {
    _timer?.cancel();
    final c = state.category;
    if (_hasCriteria(c)) {
      _search(c);
    } else {
      _reset(c);
    }
  }

  void setCategory(SearchCategory c) {
    if (c == state.category) return;
    _timer?.cancel();
    state = state.copyWith(category: c);
    _ensureFresh(c);
  }

  /// Returns the problem when the filters are not valid (nothing changes).
  FilterIssue? applyFilters(SearchFilters filters) {
    final issue = filters.validate(state.category);
    if (issue != null) return issue;
    _timer?.cancel();
    state = state.copyWith(filters: filters);
    _ensureFresh(state.category);
    return null;
  }

  void removeFilter(FilterToken token) =>
      applyFilters(state.filters.remove(token));

  void clearFilters() => applyFilters(const SearchFilters());

  void retry() {
    _timer?.cancel();
    final c = state.category;
    if (_hasCriteria(c)) _search(c);
  }

  /// Next page of the active category (scroll or retry).
  void loadMore() {
    final c = state.category;
    final sig = _signature(c);
    final bool ok;
    if (c == SearchCategory.tournaments) {
      final b = state.tournaments;
      ok = b.phase == SearchPhase.loaded &&
          b.hasMore &&
          !b.loadingMore &&
          !b.loadMoreFailed &&
          b.signature == sig;
    } else {
      final b = state.teams;
      ok = b.phase == SearchPhase.loaded &&
          b.hasMore &&
          !b.loadingMore &&
          !b.loadMoreFailed &&
          b.signature == sig;
    }
    if (ok) unawaited(_load(c, more: true));
  }

  /// "Try again" after a failed next page (scrolling does not retry alone).
  void retryLoadMore() {
    final c = state.category;
    if (c == SearchCategory.tournaments) {
      state = state.copyWith(
        tournaments: state.tournaments.copyWith(loadMoreFailed: false),
      );
    } else {
      state = state.copyWith(
        teams: state.teams.copyWith(loadMoreFailed: false),
      );
    }
    loadMore();
  }

  // ---- internals ---------------------------------------------------------

  bool _hasCriteria(SearchCategory c) =>
      state.query.isNotEmpty || state.filters.activeCount(c) > 0;

  String _signature(SearchCategory c) =>
      '${c.name}|${state.query}|${state.filters.signature(c)}';

  void _reset(SearchCategory c) {
    _seq[c] = _seq[c]! + 1;
    if (c == SearchCategory.tournaments) {
      state = state.copyWith(
        tournaments: ResultBucket<TournamentSearchItem>.initial(),
      );
    } else {
      state = state.copyWith(teams: ResultBucket<TeamSearchItem>.initial());
    }
  }

  void _ensureFresh(SearchCategory c) {
    if (!_hasCriteria(c)) {
      _reset(c);
      return;
    }
    final String sig;
    final SearchPhase phase;
    if (c == SearchCategory.tournaments) {
      sig = state.tournaments.signature;
      phase = state.tournaments.phase;
    } else {
      sig = state.teams.signature;
      phase = state.teams.phase;
    }
    if (phase == SearchPhase.initial || sig != _signature(c)) _search(c);
  }

  void _search(SearchCategory c) => unawaited(_load(c, more: false));

  bool _stale(SearchCategory c, int seq) => _disposed || _seq[c] != seq;

  Future<void> _load(SearchCategory c, {required bool more}) {
    final repo = ref.read(searchRepositoryProvider);
    final query = state.query;
    final filters = state.filters;
    final sig = _signature(c);
    SearchRequest request(int offset) => SearchRequest(
          query: query,
          filters: filters,
          offset: offset,
          limit: pageSize,
        );

    if (c == SearchCategory.tournaments) {
      return _runPage<TournamentSearchItem>(
        category: c,
        read: () => state.tournaments,
        write: (b) => state = state.copyWith(tournaments: b),
        fetch: (o) => repo.searchTournaments(request(o)),
        signature: sig,
        more: more,
      );
    }
    return _runPage<TeamSearchItem>(
      category: c,
      read: () => state.teams,
      write: (b) => state = state.copyWith(teams: b),
      fetch: (o) => repo.searchTeams(request(o)),
      signature: sig,
      more: more,
    );
  }

  List<T> _dedupe<T extends SearchItem>(List<T> items) {
    final seen = <String>{};
    return [
      for (final item in items)
        if (seen.add(item.id)) item,
    ];
  }

  Future<void> _runPage<T extends SearchItem>({
    required SearchCategory category,
    required ResultBucket<T> Function() read,
    required void Function(ResultBucket<T>) write,
    required Future<SearchPageResult<T>> Function(int offset) fetch,
    required String signature,
    required bool more,
  }) async {
    final int seq = _seq[category]! + 1;
    _seq[category] = seq;
    final before = read();
    write(
      more
          ? before.copyWith(loadingMore: true, loadMoreFailed: false)
          : ResultBucket<T>(
              items: <T>[],
              phase: SearchPhase.loading,
              signature: signature,
            ),
    );
    try {
      final page = await fetch(more ? before.nextOffset : 0);
      if (_stale(category, seq)) return;
      final merged =
          _dedupe<T>(more ? [...before.items, ...page.items] : page.items);
      write(
        ResultBucket<T>(
          items: merged,
          phase: SearchPhase.loaded,
          hasMore: page.hasMore,
          fromCache: page.fromCache,
          signature: signature,
          nextOffset: (more ? before.nextOffset : 0) + page.items.length,
        ),
      );
    } on SearchException catch (e) {
      if (_stale(category, seq)) return;
      write(_failed(before, more, signature, e.kind));
    } catch (_) {
      if (_stale(category, seq)) return;
      write(_failed(before, more, signature, SearchFailureKind.server));
    }
  }

  ResultBucket<T> _failed<T extends SearchItem>(
    ResultBucket<T> before,
    bool more,
    String signature,
    SearchFailureKind kind,
  ) {
    if (more) {
      return before.copyWith(loadingMore: false, loadMoreFailed: true);
    }
    return ResultBucket<T>(
      items: <T>[],
      phase: SearchPhase.error,
      failure: kind,
      signature: signature,
    );
  }
}
