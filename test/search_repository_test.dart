import 'package:bd_sports/features/search/data/search_repository.dart';
import 'package:bd_sports/features/search/domain/search_filters.dart';
import 'package:bd_sports/features/search/domain/search_models.dart';
import 'package:flutter_test/flutter_test.dart';

class _Local implements LocalSearchSource {
  _Local(this.items);

  final List<TournamentSearchItem> items;

  @override
  Future<List<TournamentSearchItem>> tournaments() async => items;

  @override
  Future<List<TeamSearchItem>> teams() async => const [];
}

class _Remote implements SearchRepository {
  _Remote(this.error);

  final SearchException? error;

  @override
  Future<SearchPageResult<TournamentSearchItem>> searchTournaments(
    SearchRequest request,
  ) async {
    if (error != null) throw error!;
    return const SearchPageResult(items: [], hasMore: false);
  }

  @override
  Future<SearchPageResult<TeamSearchItem>> searchTeams(
    SearchRequest request,
  ) async {
    if (error != null) throw error!;
    return const SearchPageResult(items: [], hasMore: false);
  }
}

SearchRequest _req(String q, {int offset = 0, int limit = 20}) => SearchRequest(
      query: q,
      filters: const SearchFilters(),
      offset: offset,
      limit: limit,
    );

void main() {
  final items = [
    const TournamentSearchItem(id: '1', name: 'Alpha Cup', statusCode: 'ongoing'),
    const TournamentSearchItem(id: '2', name: 'Beta Cup', statusCode: 'ongoing'),
  ];

  test('network failure falls back to saved data, marked fromCache', () async {
    final repo = CompositeSearchRepository(
      remote: _Remote(const SearchException(SearchFailureKind.network)),
      local: LocalSearchRepository(_Local(items)),
    );
    final r = await repo.searchTournaments(_req('alpha'));
    expect(r.fromCache, isTrue);
    expect(r.items.map((e) => e.id), ['1']);
  });

  test('server failure is not hidden', () async {
    final repo = CompositeSearchRepository(
      remote: _Remote(const SearchException(SearchFailureKind.server)),
      local: LocalSearchRepository(_Local(items)),
    );
    await expectLater(
      repo.searchTournaments(_req('alpha')),
      throwsA(
        isA<SearchException>()
            .having((e) => e.kind, 'kind', SearchFailureKind.server),
      ),
    );
  });

  test('local search pages its results', () async {
    final repo = LocalSearchRepository(_Local(items));
    final first = await repo.searchTournaments(_req('cup', limit: 1));
    expect(first.items.length, 1);
    expect(first.hasMore, isTrue);
    final second =
        await repo.searchTournaments(_req('cup', offset: 1, limit: 1));
    expect(second.items.length, 1);
    expect(second.hasMore, isFalse);
  });

  test('big local lists are filtered without error', () async {
    final big = [
      for (var i = 0; i < LocalSearchRepository.isolateThreshold + 50; i++)
        TournamentSearchItem(id: 'id$i', name: 'Cup $i', statusCode: 'ongoing'),
    ];
    final r = await LocalSearchRepository(_Local(big))
        .searchTournaments(_req('cup 4', limit: 50));
    expect(r.items, isNotEmpty);
    expect(r.items.every((e) => e.name.toLowerCase().contains('cup 4')), isTrue);
  });

  test('empty saved data gives an empty fromCache page', () async {
    final r = await LocalSearchRepository(const EmptyLocalSearchSource())
        .searchTournaments(_req('x'));
    expect(r.items, isEmpty);
    expect(r.fromCache, isTrue);
  });
}
