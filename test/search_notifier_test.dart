import 'dart:async';

import 'package:bd_sports/features/search/application/search_notifier.dart';
import 'package:bd_sports/features/search/application/search_providers.dart';
import 'package:bd_sports/features/search/application/search_state.dart';
import 'package:bd_sports/features/search/data/search_repository.dart';
import 'package:bd_sports/features/search/domain/search_filters.dart';
import 'package:bd_sports/features/search/domain/search_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRepo implements SearchRepository {
  final List<SearchRequest> tournamentCalls = [];
  final List<SearchRequest> teamCalls = [];
  Future<SearchPageResult<TournamentSearchItem>> Function(SearchRequest)?
      tournamentHandler;

  @override
  Future<SearchPageResult<TournamentSearchItem>> searchTournaments(
    SearchRequest request,
  ) {
    tournamentCalls.add(request);
    final h = tournamentHandler;
    if (h != null) return h(request);
    return Future.value(
      SearchPageResult(
        items: [
          TournamentSearchItem(
            id: request.query.isEmpty ? 'x' : request.query,
            name: 'Cup ${request.query}',
            statusCode: 'ongoing',
          ),
        ],
        hasMore: false,
      ),
    );
  }

  @override
  Future<SearchPageResult<TeamSearchItem>> searchTeams(SearchRequest request) {
    teamCalls.add(request);
    return Future.value(
      const SearchPageResult(
        items: [TeamSearchItem(id: 't1', name: 'Team One')],
        hasMore: false,
      ),
    );
  }
}

Future<void> _wait([int ms = 80]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

ProviderContainer _container(_FakeRepo repo) {
  final c = ProviderContainer(
    overrides: [
      searchRepositoryProvider.overrideWithValue(repo),
      searchDebounceProvider.overrideWithValue(const Duration(milliseconds: 20)),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('debounce: fast typing makes one request', () async {
    final repo = _FakeRepo();
    final c = _container(repo);
    final n = c.read(searchProvider.notifier);
    n.setQuery('a');
    n.setQuery('ab');
    n.setQuery('abc');
    await _wait();
    expect(repo.tournamentCalls.length, 1);
    expect(repo.tournamentCalls.single.query, 'abc');
    expect(c.read(searchProvider).tournaments.phase, SearchPhase.loaded);
  });

  test('empty query without filters does not search', () async {
    final repo = _FakeRepo();
    final c = _container(repo);
    final n = c.read(searchProvider.notifier);
    n.setQuery('   ');
    n.submit();
    await _wait();
    expect(repo.tournamentCalls, isEmpty);
    expect(c.read(searchProvider).tournaments.phase, SearchPhase.initial);
  });

  test('query is trimmed and kept in state', () async {
    final repo = _FakeRepo();
    final c = _container(repo);
    c.read(searchProvider.notifier).setQuery('  cup  ');
    expect(c.read(searchProvider).query, 'cup');
  });

  test('switching category searches teams only then', () async {
    final repo = _FakeRepo();
    final c = _container(repo);
    final n = c.read(searchProvider.notifier);
    n.setQuery('cup');
    await _wait();
    expect(repo.teamCalls, isEmpty);
    n.setCategory(SearchCategory.teams);
    await _wait();
    expect(repo.teamCalls.length, 1);
    expect(c.read(searchProvider).teams.items.single.id, 't1');
    // Going back does not search again: same query and filters.
    n.setCategory(SearchCategory.tournaments);
    await _wait();
    expect(repo.tournamentCalls.length, 1);
  });

  test('filters alone start a search, removing the last one resets', () async {
    final repo = _FakeRepo();
    final c = _container(repo);
    final n = c.read(searchProvider.notifier);
    expect(
      n.applyFilters(const SearchFilters(fee: FeeFilter.free)),
      isNull,
    );
    await _wait();
    expect(repo.tournamentCalls.length, 1);
    n.removeFilter(const FilterToken(FilterKind.fee, FeeFilter.free));
    await _wait();
    expect(c.read(searchProvider).tournaments.phase, SearchPhase.initial);
  });

  test('invalid filters are refused and nothing changes', () async {
    final repo = _FakeRepo();
    final c = _container(repo);
    final n = c.read(searchProvider.notifier);
    final issue = n.applyFilters(
      SearchFilters(
        startDate: DateTime(2026, 5, 10),
        endDate: DateTime(2026, 5, 1),
      ),
    );
    expect(issue, FilterIssue.dateRange);
    await _wait();
    expect(repo.tournamentCalls, isEmpty);
    expect(c.read(searchProvider).filters.startDate, isNull);
  });

  test('clearFilters keeps the search text', () async {
    final repo = _FakeRepo();
    final c = _container(repo);
    final n = c.read(searchProvider.notifier);
    n.setQuery('cup');
    n.applyFilters(const SearchFilters(fee: FeeFilter.paid));
    await _wait();
    n.clearFilters();
    await _wait();
    expect(c.read(searchProvider).query, 'cup');
    expect(c.read(searchProvider).filters.activeCount(SearchCategory.tournaments), 0);
    expect(repo.tournamentCalls.last.filters.fee, FeeFilter.all);
  });

  test('pagination loads pages and removes duplicates', () async {
    final repo = _FakeRepo();
    final all = [
      for (var i = 0; i < 45; i++)
        TournamentSearchItem(id: 'id${i % 43}', name: 'N$i', statusCode: 'ongoing'),
    ];
    repo.tournamentHandler = (r) async {
      final end = (r.offset + r.limit).clamp(0, all.length);
      return SearchPageResult(
        items: all.sublist(r.offset, end),
        hasMore: end < all.length,
      );
    };
    final c = _container(repo);
    final n = c.read(searchProvider.notifier);
    n.setQuery('n');
    await _wait();
    expect(c.read(searchProvider).tournaments.items.length, 20);
    n.loadMore();
    await _wait();
    n.loadMore();
    await _wait();
    final b = c.read(searchProvider).tournaments;
    expect(b.hasMore, isFalse);
    expect(b.items.map((e) => e.id).toSet().length, b.items.length);
    expect(b.items.length, 43);
  });

  test('network error then retry', () async {
    final repo = _FakeRepo();
    var fail = true;
    repo.tournamentHandler = (r) async {
      if (fail) throw const SearchException(SearchFailureKind.network);
      return const SearchPageResult(
        items: [TournamentSearchItem(id: '1', name: 'Cup', statusCode: 'ongoing')],
        hasMore: false,
      );
    };
    final c = _container(repo);
    final n = c.read(searchProvider.notifier);
    n.setQuery('cup');
    await _wait();
    var b = c.read(searchProvider).tournaments;
    expect(b.phase, SearchPhase.error);
    expect(b.failure, SearchFailureKind.network);
    expect(b.items, isEmpty);
    fail = false;
    n.retry();
    await _wait();
    b = c.read(searchProvider).tournaments;
    expect(b.phase, SearchPhase.loaded);
    expect(b.items.length, 1);
  });

  test('results from saved data are marked fromCache', () async {
    final repo = _FakeRepo();
    repo.tournamentHandler = (r) async => const SearchPageResult(
          items: [TournamentSearchItem(id: '1', name: 'Cup', statusCode: 'ongoing')],
          hasMore: false,
          fromCache: true,
        );
    final c = _container(repo);
    c.read(searchProvider.notifier).setQuery('cup');
    await _wait();
    expect(c.read(searchProvider).tournaments.fromCache, isTrue);
  });

  test('a slow old response never replaces a newer one', () async {
    final repo = _FakeRepo();
    final gate = Completer<void>();
    repo.tournamentHandler = (r) async {
      if (r.query == 'a') await gate.future;
      return SearchPageResult(
        items: [
          TournamentSearchItem(id: r.query, name: 'Cup ${r.query}', statusCode: 'ongoing'),
        ],
        hasMore: false,
      );
    };
    final c = _container(repo);
    final n = c.read(searchProvider.notifier);
    n.setQuery('a');
    await _wait(50);
    n.setQuery('b');
    await _wait(50);
    gate.complete();
    await _wait(50);
    expect(c.read(searchProvider).tournaments.items.single.id, 'b');
  });

  test('server error is shown as error, not hidden by local data', () async {
    final repo = _FakeRepo();
    repo.tournamentHandler =
        (r) async => throw const SearchException(SearchFailureKind.server);
    final c = _container(repo);
    c.read(searchProvider.notifier).setQuery('cup');
    await _wait();
    expect(c.read(searchProvider).tournaments.failure, SearchFailureKind.server);
  });
}
