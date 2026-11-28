import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/home_repository.dart';
import '../domain/location.dart';
import '../domain/match_summary.dart';
import '../domain/sport.dart';
import '../domain/tournament.dart';
import '../domain/viewer.dart';
import 'bd_time.dart';
import 'home_filters.dart';
import 'rules.dart';
import 'section_state.dart';

enum HomeSectionId { featured, nearby, newest, upcoming, popular, matches }

/// Owns all Home Page state using plain [ValueNotifier]s (no extra
/// state-management dependency). Every section has its own notifier so a
/// widget only rebuilds when *its* section changes.
///
/// Create it once above the Home Page (e.g. in the app shell / DI container)
/// so the selected sport and location survive normal navigation, and call
/// [dispose] when the owner goes away.
class HomeController {
  HomeController({
    required HomeRepository repository,
    HomeFilterStore? store,
    DateTime Function()? clock,
    Duration debounce = const Duration(milliseconds: 250),
    Duration requestTimeout = const Duration(seconds: 15),
    this.sectionLimit = 10,
    this.matchLimit = 30,
  })  : _repository = repository,
        _store = store,
        _clock = clock ?? DateTime.now,
        _debounce = debounce,
        _timeout = requestTimeout;

  final HomeRepository _repository;
  final HomeFilterStore? _store;
  final DateTime Function() _clock;
  final Duration _debounce;
  final Duration _timeout;

  /// Max items requested per tournament section (no unbounded queries).
  final int sectionLimit;

  /// Max matches requested for the two-day window.
  final int matchLimit;

  final ValueNotifier<HomeFilters> _filters =
      ValueNotifier<HomeFilters>(const HomeFilters());
  final ValueNotifier<HomeViewer> _viewer =
      ValueNotifier<HomeViewer>(HomeViewer.guest);
  final ValueNotifier<ResolvedLocation> _location =
      ValueNotifier<ResolvedLocation>(
    const ResolvedLocation(scope: LocationScope.nearby),
  );

  final ValueNotifier<SectionState<Tournament>> _featured =
      ValueNotifier<SectionState<Tournament>>(SectionState<Tournament>.loading());
  final ValueNotifier<SectionState<Tournament>> _nearby =
      ValueNotifier<SectionState<Tournament>>(SectionState<Tournament>.loading());
  final ValueNotifier<SectionState<Tournament>> _newest =
      ValueNotifier<SectionState<Tournament>>(SectionState<Tournament>.loading());
  final ValueNotifier<SectionState<Tournament>> _upcoming =
      ValueNotifier<SectionState<Tournament>>(SectionState<Tournament>.loading());
  final ValueNotifier<SectionState<Tournament>> _popular =
      ValueNotifier<SectionState<Tournament>>(SectionState<Tournament>.loading());
  final ValueNotifier<SectionState<MatchSummary>> _today =
      ValueNotifier<SectionState<MatchSummary>>(
    SectionState<MatchSummary>.loading(),
  );
  final ValueNotifier<SectionState<MatchSummary>> _tomorrow =
      ValueNotifier<SectionState<MatchSummary>>(
    SectionState<MatchSummary>.loading(),
  );

  ValueListenable<HomeFilters> get filters => _filters;
  ValueListenable<HomeViewer> get viewer => _viewer;
  ValueListenable<ResolvedLocation> get location => _location;
  ValueListenable<SectionState<Tournament>> get featured => _featured;
  ValueListenable<SectionState<Tournament>> get nearby => _nearby;
  ValueListenable<SectionState<Tournament>> get newest => _newest;
  ValueListenable<SectionState<Tournament>> get upcoming => _upcoming;
  ValueListenable<SectionState<Tournament>> get popular => _popular;
  ValueListenable<SectionState<MatchSummary>> get today => _today;
  ValueListenable<SectionState<MatchSummary>> get tomorrow => _tomorrow;

  late final Listenable sectionChanges = Listenable.merge(<Listenable>[
    _featured,
    _nearby,
    _newest,
    _upcoming,
    _popular,
    _today,
    _tomorrow,
  ]);

  /// True when at least one section failed because the device is offline.
  bool get isOfflineAffected =>
      <ValueNotifier<SectionState<Object?>>>[
        _featured,
        _nearby,
        _newest,
        _upcoming,
        _popular,
        _today,
        _tomorrow,
      ].any((n) => n.value.failure == HomeFailureKind.offline);

  bool _disposed = false;
  Future<void>? _loadFuture;
  Future<void>? _viewerInFlight;
  bool _viewerLoaded = false;
  HomeFailureKind? _viewerFailure;
  bool _scopeChosenByUser = false;
  DateTime? _matchesDayStartUtc;
  Timer? _timer;
  final Set<HomeSectionId> _pending = <HomeSectionId>{};
  final Map<HomeSectionId, int> _tokens = <HomeSectionId, int>{};

  DateTime _nowUtc() => _clock().toUtc();
  Sport? get _sport => _filters.value.sport.sport;

  // ---------------------------------------------------------------- public

  /// Initial load. Safe to call more than once; only the first call loads.
  Future<void> load() => _loadFuture ??= _initialLoad();

  /// Pull-to-refresh. Keeps visible content on screen while reloading.
  Future<void> refresh() async {
    await Future.wait(<Future<void>>[
      _ensureViewer(force: true).then((_) => _loadNearby(showLoading: false)),
      _loadFeatured(showLoading: false),
      _loadNew(showLoading: false),
      _loadUpcoming(showLoading: false),
      _loadPopular(showLoading: false),
      _loadMatches(showLoading: false),
    ]);
  }

  void retry(HomeSectionId id) {
    switch (id) {
      case HomeSectionId.featured:
        _loadFeatured();
      case HomeSectionId.nearby:
        _ensureViewer(force: !_viewerLoaded).then((_) => _loadNearby());
      case HomeSectionId.newest:
        _loadNew();
      case HomeSectionId.upcoming:
        _loadUpcoming();
      case HomeSectionId.popular:
        _loadPopular();
      case HomeSectionId.matches:
        _loadMatches();
    }
  }

  void selectSport(SportFilter sport) {
    if (_filters.value.sport == sport) return;
    _filters.value = _filters.value.copyWith(sport: sport);
    _persist();
    _schedule(<HomeSectionId>{
      HomeSectionId.featured,
      HomeSectionId.nearby,
      HomeSectionId.newest,
      HomeSectionId.upcoming,
      HomeSectionId.popular,
      HomeSectionId.matches,
    });
  }

  void selectScope(LocationScope scope) {
    _scopeChosenByUser = true;
    if (_filters.value.scope == scope) return;
    _filters.value = _filters.value.copyWith(scope: scope);
    _persist();
    _recomputeLocation();
    _schedule(<HomeSectionId>{HomeSectionId.nearby});
  }

  /// Call when the app returns to the foreground: if the Bangladesh calendar
  /// day changed while backgrounded, "today" and "tomorrow" are reloaded.
  void onAppResumed() {
    if (_disposed || _loadFuture == null) return;
    final startedDay = _matchesDayStartUtc;
    if (startedDay != null && BdTime.startOfDayUtc(_nowUtc()) != startedDay) {
      _loadMatches(showLoading: false);
    }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _filters.dispose();
    _viewer.dispose();
    _location.dispose();
    _featured.dispose();
    _nearby.dispose();
    _newest.dispose();
    _upcoming.dispose();
    _popular.dispose();
    _today.dispose();
    _tomorrow.dispose();
  }

  // --------------------------------------------------------------- loading

  Future<void> _initialLoad() async {
    final saved = await _readSaved();
    if (_disposed) return;
    if (saved != null) {
      _filters.value = saved;
      _scopeChosenByUser = true;
    }
    await Future.wait(<Future<void>>[
      _ensureViewer().then((_) => _loadNearby()),
      _loadFeatured(),
      _loadNew(),
      _loadUpcoming(),
      _loadPopular(),
      _loadMatches(),
    ]);
  }

  Future<HomeFilters?> _readSaved() async {
    try {
      return await _store?.read();
    } catch (_) {
      return null;
    }
  }

  void _persist() {
    final store = _store;
    if (store == null) return;
    final snapshot = _filters.value;
    store.write(snapshot).catchError((Object _) {});
  }

  Future<void> _ensureViewer({bool force = false}) {
    if (_viewerLoaded && !force) return Future<void>.value();
    return _viewerInFlight ??=
        _fetchViewer().whenComplete(() => _viewerInFlight = null);
  }

  Future<void> _fetchViewer() async {
    try {
      final value = await _repository.loadViewer().timeout(_timeout);
      if (_disposed) return;
      _viewer.value = value;
      _viewerLoaded = true;
      _viewerFailure = null;
    } catch (error) {
      _viewerFailure = _kindOf(error);
      _debugLog('viewer', error);
    }
    _recomputeLocation();
  }

  void _recomputeLocation() {
    if (_disposed) return;
    var scope = _filters.value.scope;
    if (!_scopeChosenByUser && _viewerLoaded) {
      // First run and the profile has no usable location: fall back to the
      // whole country *visibly* (the selector shows "All Bangladesh").
      final resolved = ResolvedLocation.resolve(scope, _viewer.value.location);
      if (resolved.isMissing) {
        scope = LocationScope.country;
        _filters.value = _filters.value.copyWith(scope: scope);
      }
    }
    _location.value = ResolvedLocation.resolve(scope, _viewer.value.location);
  }

  Future<void> _loadFeatured({bool showLoading = true}) {
    final sport = _sport;
    return _run<Tournament>(HomeSectionId.featured, _featured, showLoading, () async {
      final raw = await _repository.featuredTournaments(sport: sport, limit: 5);
      return TournamentRules.featured(raw, sport: sport);
    });
  }

  Future<void> _loadNearby({bool showLoading = true}) async {
    if (!_viewerLoaded) {
      final failure = _viewerFailure;
      _bump(HomeSectionId.nearby);
      _nearby.value = SectionState<Tournament>.error(
        failure ?? HomeFailureKind.unknown,
      );
      return;
    }
    final loc = _location.value;
    if (loc.isMissing) {
      _bump(HomeSectionId.nearby);
      _nearby.value = SectionState<Tournament>.needsLocation();
      return;
    }
    final sport = _sport;
    await _run<Tournament>(HomeSectionId.nearby, _nearby, showLoading, () async {
      final raw = await _repository.nearbyTournaments(
        location: loc.query,
        sport: sport,
        limit: sectionLimit,
      );
      return TournamentRules.soonestFirst(raw, sport: sport);
    });
  }

  Future<void> _loadNew({bool showLoading = true}) {
    final sport = _sport;
    return _run<Tournament>(HomeSectionId.newest, _newest, showLoading, () async {
      final raw = await _repository.newTournaments(
        sport: sport,
        limit: sectionLimit,
      );
      return TournamentRules.newest(raw, sport: sport);
    });
  }

  Future<void> _loadUpcoming({bool showLoading = true}) {
    final sport = _sport;
    final nowUtc = _nowUtc();
    return _run<Tournament>(HomeSectionId.upcoming, _upcoming, showLoading, () async {
      final raw = await _repository.upcomingTournaments(
        sport: sport,
        fromUtc: BdTime.startOfDayUtc(nowUtc),
        limit: sectionLimit,
      );
      return TournamentRules.upcoming(raw, nowUtc: nowUtc, sport: sport);
    });
  }

  Future<void> _loadPopular({bool showLoading = true}) async {
    if (!_repository.supportsPopularity) {
      _bump(HomeSectionId.popular);
      _popular.value = SectionState<Tournament>.unavailable();
      return;
    }
    final sport = _sport;
    await _run<Tournament>(HomeSectionId.popular, _popular, showLoading, () async {
      final raw = await _repository.popularTournaments(
        sport: sport,
        limit: sectionLimit,
      );
      return TournamentRules.popular(raw, sport: sport);
    });
  }

  /// One request covers today + tomorrow (Bangladesh days); the result is
  /// split locally into two disjoint ranges so nothing is duplicated.
  Future<void> _loadMatches({bool showLoading = true}) async {
    final token = _bump(HomeSectionId.matches);
    if (showLoading || _today.value.status != SectionStatus.ready) {
      _today.value = SectionState<MatchSummary>.loading();
      _tomorrow.value = SectionState<MatchSummary>.loading();
    }
    final nowUtc = _nowUtc();
    final todayStart = BdTime.startOfDayUtc(nowUtc);
    final tomorrowStart = BdTime.startOfDayUtc(nowUtc, dayOffset: 1);
    final dayAfterStart = BdTime.startOfDayUtc(nowUtc, dayOffset: 2);
    final sport = _sport;
    try {
      final raw = await _repository
          .matches(
            startUtc: todayStart,
            endUtc: dayAfterStart,
            sport: sport,
            limit: matchLimit,
          )
          .timeout(_timeout);
      if (_isStale(HomeSectionId.matches, token)) return;
      _matchesDayStartUtc = todayStart;
      _today.value = SectionState<MatchSummary>.ready(
        MatchRules.forRange(
          raw,
          startUtc: todayStart,
          endUtc: tomorrowStart,
          sport: sport,
        ),
      );
      _tomorrow.value = SectionState<MatchSummary>.ready(
        MatchRules.forRange(
          raw,
          startUtc: tomorrowStart,
          endUtc: dayAfterStart,
          sport: sport,
        ),
      );
    } catch (error) {
      if (_isStale(HomeSectionId.matches, token)) return;
      _debugLog('matches', error);
      final kind = _kindOf(error);
      _today.value = SectionState<MatchSummary>.error(kind);
      _tomorrow.value = SectionState<MatchSummary>.error(kind);
    }
  }

  Future<void> _run<T>(
    HomeSectionId id,
    ValueNotifier<SectionState<T>> target,
    bool showLoading,
    Future<List<T>> Function() fetch,
  ) async {
    final token = _bump(id);
    if (showLoading || target.value.status != SectionStatus.ready) {
      target.value = SectionState<T>.loading();
    }
    try {
      final items = await fetch().timeout(_timeout);
      if (_isStale(id, token)) return;
      target.value = SectionState<T>.ready(items);
    } catch (error) {
      if (_isStale(id, token)) return;
      _debugLog(id.name, error);
      target.value = SectionState<T>.error(_kindOf(error));
    }
  }

  // ------------------------------------------------------------ scheduling

  /// Invalidates in-flight requests for [ids], shows skeletons immediately
  /// (so stale content for the previous filter never lingers), and reloads
  /// after a short debounce so rapid taps trigger a single request.
  void _schedule(Set<HomeSectionId> ids) {
    if (_disposed) return;
    _pending.addAll(ids);
    for (final id in ids) {
      _bump(id);
    }
    if (ids.contains(HomeSectionId.featured)) {
      _featured.value = SectionState<Tournament>.loading();
    }
    if (ids.contains(HomeSectionId.nearby)) {
      _nearby.value = SectionState<Tournament>.loading();
    }
    if (ids.contains(HomeSectionId.newest)) {
      _newest.value = SectionState<Tournament>.loading();
    }
    if (ids.contains(HomeSectionId.upcoming)) {
      _upcoming.value = SectionState<Tournament>.loading();
    }
    if (ids.contains(HomeSectionId.popular) && _repository.supportsPopularity) {
      _popular.value = SectionState<Tournament>.loading();
    }
    if (ids.contains(HomeSectionId.matches)) {
      _today.value = SectionState<MatchSummary>.loading();
      _tomorrow.value = SectionState<MatchSummary>.loading();
    }
    _timer?.cancel();
    _timer = Timer(_debounce, _flush);
  }

  void _flush() {
    if (_disposed) return;
    final ids = Set<HomeSectionId>.of(_pending);
    _pending.clear();
    for (final id in ids) {
      switch (id) {
        case HomeSectionId.featured:
          _loadFeatured();
        case HomeSectionId.nearby:
          _loadNearby();
        case HomeSectionId.newest:
          _loadNew();
        case HomeSectionId.upcoming:
          _loadUpcoming();
        case HomeSectionId.popular:
          _loadPopular();
        case HomeSectionId.matches:
          _loadMatches();
      }
    }
  }

  // --------------------------------------------------------------- helpers

  int _bump(HomeSectionId id) {
    final next = (_tokens[id] ?? 0) + 1;
    _tokens[id] = next;
    return next;
  }

  bool _isStale(HomeSectionId id, int token) =>
      _disposed || _tokens[id] != token;

  HomeFailureKind _kindOf(Object error) {
    if (error is HomeDataException) return error.kind;
    if (error is TimeoutException) return HomeFailureKind.timeout;
    return HomeFailureKind.unknown;
  }

  /// Debug-only and type-only: never logs messages, URLs, tokens or user data.
  void _debugLog(String what, Object error) {
    if (kDebugMode) {
      debugPrint('Home "$what" failed: ${error.runtimeType}');
    }
  }
}
