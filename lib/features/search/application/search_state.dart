import '../data/search_repository.dart';
import '../domain/search_filters.dart';
import '../domain/search_models.dart';

enum SearchPhase { initial, loading, loaded, error }

/// Results of one category.
class ResultBucket<T extends SearchItem> {
  const ResultBucket({
    required this.items,
    required this.phase,
    this.hasMore = false,
    this.loadingMore = false,
    this.loadMoreFailed = false,
    this.fromCache = false,
    this.failure,
    this.signature = '',
    this.nextOffset = 0,
  });

  factory ResultBucket.initial() =>
      ResultBucket<T>(items: <T>[], phase: SearchPhase.initial);

  final List<T> items;
  final SearchPhase phase;
  final bool hasMore;
  final bool loadingMore;
  final bool loadMoreFailed;

  /// True when the list comes from data saved on the phone.
  final bool fromCache;
  final SearchFailureKind? failure;

  /// Which query and filters these results belong to.
  final String signature;

  /// How many server rows were already used (for the next page).
  final int nextOffset;

  ResultBucket<T> copyWith({bool? loadingMore, bool? loadMoreFailed}) =>
      ResultBucket<T>(
        items: items,
        phase: phase,
        hasMore: hasMore,
        loadingMore: loadingMore ?? this.loadingMore,
        loadMoreFailed: loadMoreFailed ?? this.loadMoreFailed,
        fromCache: fromCache,
        failure: failure,
        signature: signature,
        nextOffset: nextOffset,
      );
}

class SearchState {
  const SearchState({
    required this.query,
    required this.category,
    required this.filters,
    required this.tournaments,
    required this.teams,
  });

  factory SearchState.initial() => SearchState(
        query: '',
        category: SearchCategory.tournaments,
        filters: const SearchFilters(),
        tournaments: ResultBucket<TournamentSearchItem>.initial(),
        teams: ResultBucket<TeamSearchItem>.initial(),
      );

  final String query;
  final SearchCategory category;
  final SearchFilters filters;
  final ResultBucket<TournamentSearchItem> tournaments;
  final ResultBucket<TeamSearchItem> teams;

  SearchState copyWith({
    String? query,
    SearchCategory? category,
    SearchFilters? filters,
    ResultBucket<TournamentSearchItem>? tournaments,
    ResultBucket<TeamSearchItem>? teams,
  }) =>
      SearchState(
        query: query ?? this.query,
        category: category ?? this.category,
        filters: filters ?? this.filters,
        tournaments: tournaments ?? this.tournaments,
        teams: teams ?? this.teams,
      );
}
