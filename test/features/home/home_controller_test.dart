import 'dart:async';

import 'package:bd_sports/features/home/home.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

// 2026-11-22 10:00Z == 16:00 on Sunday 22 Nov in Bangladesh.
final DateTime _now = DateTime.utc(2026, 11, 22, 10);

HomeController _controller(
  FakeHomeRepository repo, {
  FakeFilterStore? store,
}) {
  return HomeController(
    repository: repo,
    store: store,
    clock: () => _now,
    debounce: Duration.zero,
  );
}

Future<void> _settle(HomeController c) async {
  await c.load();
  await pumpEventQueue();
}

void main() {
  test('initial state is loading for every section', () {
    final repo = FakeHomeRepository();
    final c = _controller(repo);
    addTearDown(c.dispose);
    expect(c.featured.value.status, SectionStatus.loading);
    expect(c.nearby.value.status, SectionStatus.loading);
    expect(c.today.value.status, SectionStatus.loading);
  });

  test('loads every section from the repository', () async {
    final repo = FakeHomeRepository()
      ..featured = <Tournament>[tournament('f', featured: true)]
      ..nearby = <Tournament>[tournament('n')]
      ..newest = <Tournament>[tournament('w', createdAt: DateTime.utc(2026, 11, 1))]
      ..upcoming = <Tournament>[
        tournament('u', startDate: DateTime.utc(2026, 12, 1)),
      ]
      ..popular = <Tournament>[tournament('p', teams: 10)];
    final c = _controller(repo);
    addTearDown(c.dispose);
    await _settle(c);

    expect(c.featured.value.items.map((t) => t.id), <String>['f']);
    expect(c.nearby.value.items.map((t) => t.id), <String>['n']);
    expect(c.newest.value.items.map((t) => t.id), <String>['w']);
    expect(c.upcoming.value.items.map((t) => t.id), <String>['u']);
    expect(c.popular.value.items.map((t) => t.id), <String>['p']);
    expect(c.nearby.value.status, SectionStatus.ready);
  });

  test('empty results become a ready-but-empty state', () async {
    final repo = FakeHomeRepository();
    final c = _controller(repo);
    addTearDown(c.dispose);
    await _settle(c);
    expect(c.nearby.value.isEmpty, isTrue);
    expect(c.today.value.isEmpty, isTrue);
    expect(c.featured.value.isEmpty, isTrue);
  });

  test('a failing section does not break the others', () async {
    final repo = FakeHomeRepository()
      ..nearbyError = const HomeDataException(HomeFailureKind.offline)
      ..newest = <Tournament>[tournament('w', createdAt: DateTime.utc(2026, 11, 1))];
    final c = _controller(repo);
    addTearDown(c.dispose);
    await _settle(c);

    expect(c.nearby.value.status, SectionStatus.error);
    expect(c.nearby.value.failure, HomeFailureKind.offline);
    expect(c.newest.value.status, SectionStatus.ready);
    expect(c.isOfflineAffected, isTrue);
  });

  test('unexpected exceptions map to the unknown failure kind', () async {
    final repo = FakeHomeRepository()..nearbyError = StateError('boom');
    final c = _controller(repo);
    addTearDown(c.dispose);
    await _settle(c);
    expect(c.nearby.value.failure, HomeFailureKind.unknown);
  });

  test('retry recovers a failed section', () async {
    final repo = FakeHomeRepository()
      ..nearbyError = const HomeDataException(HomeFailureKind.server);
    final c = _controller(repo);
    addTearDown(c.dispose);
    await _settle(c);
    expect(c.nearby.value.status, SectionStatus.error);

    repo
      ..nearbyError = null
      ..nearby = <Tournament>[tournament('n')];
    c.retry(HomeSectionId.nearby);
    await pumpEventQueue();
    expect(c.nearby.value.status, SectionStatus.ready);
    expect(c.nearby.value.items.single.id, 'n');
  });

  test('viewer failure surfaces as a nearby error, not "no location"', () async {
    final repo = FakeHomeRepository()
      ..viewerError = const HomeDataException(HomeFailureKind.offline);
    final c = _controller(repo);
    addTearDown(c.dispose);
    await _settle(c);
    expect(c.nearby.value.status, SectionStatus.error);
    expect(c.nearby.value.failure, HomeFailureKind.offline);
  });

  group('location', () {
    test('profile-based nearby queries the most specific area', () async {
      final repo = FakeHomeRepository();
      final c = _controller(repo);
      addTearDown(c.dispose);
      await _settle(c);
      expect(c.location.value.scope, LocationScope.nearby);
      expect(
        repo.lastNearbyQuery,
        const LocationQuery(level: AreaLevel.union, areaId: 'u1'),
      );
    });

    test('first run without a saved profile location falls back to all Bangladesh visibly', () async {
      final repo = FakeHomeRepository(viewer: const HomeViewer(user: HomeUser(displayName: 'Rafi')));
      final c = _controller(repo);
      addTearDown(c.dispose);
      await _settle(c);
      expect(c.location.value.scope, LocationScope.country);
      expect(c.filters.value.scope, LocationScope.country);
      expect(repo.lastNearbyQuery, LocationQuery.nationwide);
      expect(c.nearby.value.status, SectionStatus.ready);
    });

    test('guest without a location also falls back to all Bangladesh', () async {
      final repo = FakeHomeRepository(viewer: HomeViewer.guest);
      final c = _controller(repo);
      addTearDown(c.dispose);
      await _settle(c);
      expect(c.location.value.scope, LocationScope.country);
    });

    test('changing the scope re-queries with the matching area', () async {
      final repo = FakeHomeRepository();
      final c = _controller(repo);
      addTearDown(c.dispose);
      await _settle(c);

      c.selectScope(LocationScope.district);
      await pumpEventQueue();
      expect(
        repo.lastNearbyQuery,
        const LocationQuery(level: AreaLevel.district, areaId: 'd1'),
      );

      c.selectScope(LocationScope.upazila);
      await pumpEventQueue();
      expect(repo.lastNearbyQuery?.level, AreaLevel.upazila);

      c.selectScope(LocationScope.country);
      await pumpEventQueue();
      expect(repo.lastNearbyQuery, LocationQuery.nationwide);
    });

    test('an explicitly chosen scope with no profile area asks for a location', () async {
      final repo = FakeHomeRepository(
        viewer: const HomeViewer(
          user: HomeUser(displayName: 'Rafi'),
          location: UserLocationProfile(district: AreaRef(id: 'd1', name: 'Dhaka')),
        ),
      );
      final c = _controller(repo);
      addTearDown(c.dispose);
      await _settle(c);
      final callsBefore = repo.nearbyCalls;

      c.selectScope(LocationScope.union);
      await pumpEventQueue();
      expect(c.nearby.value.status, SectionStatus.needsLocation);
      expect(repo.nearbyCalls, callsBefore, reason: 'no unrelated data is fetched');
      expect(c.location.value.isMissing, isTrue);
    });

    test('location change only reloads the location-driven section', () async {
      final repo = FakeHomeRepository();
      final c = _controller(repo);
      addTearDown(c.dispose);
      await _settle(c);
      final matchCalls = repo.matchCalls;

      c.selectScope(LocationScope.district);
      await pumpEventQueue();
      expect(repo.matchCalls, matchCalls);
    });
  });

  group('sport category', () {
    test('football selection requests football and filters defensively', () async {
      final repo = FakeHomeRepository()
        ..nearby = <Tournament>[
          tournament('f', sport: Sport.football),
          tournament('c', sport: Sport.cricket),
        ];
      final c = _controller(repo);
      addTearDown(c.dispose);
      await _settle(c);
      expect(c.nearby.value.items.length, 2, reason: 'All shows both sports');

      c.selectSport(SportFilter.football);
      await pumpEventQueue();
      expect(repo.lastNearbySport, Sport.football);
      expect(c.nearby.value.items.map((t) => t.id), <String>['f']);
    });

    test('cricket selection shows only cricket content', () async {
      final repo = FakeHomeRepository()
        ..nearby = <Tournament>[
          tournament('f', sport: Sport.football),
          tournament('c', sport: Sport.cricket),
        ]
        ..matchList = <MatchSummary>[
          match('m1', DateTime.utc(2026, 11, 22, 12), sport: Sport.football),
          match('m2', DateTime.utc(2026, 11, 22, 13), sport: Sport.cricket),
        ];
      final c = _controller(repo);
      addTearDown(c.dispose);
      await _settle(c);

      c.selectSport(SportFilter.cricket);
      await pumpEventQueue();
      expect(c.nearby.value.items.map((t) => t.id), <String>['c']);
      expect(c.today.value.items.map((m) => m.id), <String>['m2']);
    });

    test('rapid taps are debounced into one reload', () async {
      final repo = FakeHomeRepository();
      final c = HomeController(
        repository: repo,
        clock: () => _now,
        debounce: const Duration(milliseconds: 30),
      );
      addTearDown(c.dispose);
      await _settle(c);
      final calls = repo.nearbyCalls;

      c.selectSport(SportFilter.football);
      c.selectSport(SportFilter.cricket);
      c.selectSport(SportFilter.all);
      await Future<void>.delayed(const Duration(milliseconds: 80));
      await pumpEventQueue();
      expect(repo.nearbyCalls, calls + 1);
    });

    test('a slow response for a previous filter never overwrites the new one', () async {
      final gate = Completer<void>();
      final repo = FakeHomeRepository()
        ..nearbyGate = gate.future
        ..nearby = <Tournament>[tournament('old')];
      final c = _controller(repo);
      addTearDown(c.dispose);
      final loading = c.load();
      await pumpEventQueue();

      repo
        ..nearbyGate = null
        ..nearby = <Tournament>[tournament('new')];
      c.selectSport(SportFilter.football);
      await pumpEventQueue();
      expect(c.nearby.value.items.map((t) => t.id), <String>['new']);

      gate.complete();
      await loading;
      await pumpEventQueue();
      expect(c.nearby.value.items.map((t) => t.id), <String>['new']);
    });
  });

  group('popular', () {
    test('is unavailable (hidden) and never fetched without a real signal', () async {
      final repo = FakeHomeRepository(popularSupported: false);
      final c = _controller(repo);
      addTearDown(c.dispose);
      await _settle(c);
      expect(c.popular.value.status, SectionStatus.unavailable);
      expect(repo.popularCalls, 0);
    });

    test('uses the backend ranking when supported', () async {
      final repo = FakeHomeRepository()
        ..popular = <Tournament>[tournament('1', teams: 30), tournament('2', teams: 8)];
      final c = _controller(repo);
      addTearDown(c.dispose);
      await _settle(c);
      expect(c.popular.value.items.map((t) => t.id), <String>['1', '2']);
    });
  });

  group('today and tomorrow', () {
    test('split by Bangladesh calendar day with no overlap', () async {
      final repo = FakeHomeRepository()
        ..matchList = <MatchSummary>[
          match('today-eve', DateTime.utc(2026, 11, 22, 12)), // 18:00 BD 22nd
          match('today-late', DateTime.utc(2026, 11, 22, 17, 59)), // 23:59 BD 22nd
          match('tomorrow-after-midnight', DateTime.utc(2026, 11, 22, 18, 30)), // 00:30 BD 23rd
          match('tomorrow-morning', DateTime.utc(2026, 11, 23, 5)), // 11:00 BD 23rd
          match('day-after', DateTime.utc(2026, 11, 24)), // 06:00 BD 24th
          match('yesterday', DateTime.utc(2026, 11, 21, 17)), // 23:00 BD 21st
        ];
      final c = _controller(repo);
      addTearDown(c.dispose);
      await _settle(c);

      expect(
        c.today.value.items.map((m) => m.id),
        <String>['today-eve', 'today-late'],
      );
      expect(
        c.tomorrow.value.items.map((m) => m.id),
        <String>['tomorrow-after-midnight', 'tomorrow-morning'],
      );
      expect(repo.lastMatchStart, DateTime.utc(2026, 11, 21, 18));
      expect(repo.lastMatchEnd, DateTime.utc(2026, 11, 23, 18));
      expect(repo.matchCalls, 1, reason: 'one request serves both sections');
    });

    test('a failed matches request marks both sections as errors', () async {
      final repo = FakeHomeRepository()
        ..matchesError = const HomeDataException(HomeFailureKind.timeout);
      final c = _controller(repo);
      addTearDown(c.dispose);
      await _settle(c);
      expect(c.today.value.status, SectionStatus.error);
      expect(c.tomorrow.value.status, SectionStatus.error);
      expect(c.today.value.failure, HomeFailureKind.timeout);
    });

    test('resuming on a new Bangladesh day reloads the matches', () async {
      var clock = _now;
      final repo = FakeHomeRepository();
      final c = HomeController(
        repository: repo,
        clock: () => clock,
        debounce: Duration.zero,
      );
      addTearDown(c.dispose);
      await _settle(c);
      final calls = repo.matchCalls;

      c.onAppResumed();
      await pumpEventQueue();
      expect(repo.matchCalls, calls, reason: 'same day: nothing to do');

      clock = clock.add(const Duration(days: 1));
      c.onAppResumed();
      await pumpEventQueue();
      expect(repo.matchCalls, calls + 1);
    });
  });

  group('persistence', () {
    test('restores saved filters and respects the saved scope', () async {
      final repo = FakeHomeRepository();
      final store = FakeFilterStore(
        const HomeFilters(sport: SportFilter.cricket, scope: LocationScope.district),
      );
      final c = _controller(repo, store: store);
      addTearDown(c.dispose);
      await _settle(c);
      expect(c.filters.value.sport, SportFilter.cricket);
      expect(c.location.value.scope, LocationScope.district);
      expect(repo.lastNearbySport, Sport.cricket);
    });

    test('writes filters when the user changes them', () async {
      final store = FakeFilterStore();
      final c = _controller(FakeHomeRepository(), store: store);
      addTearDown(c.dispose);
      await _settle(c);
      c.selectSport(SportFilter.football);
      await pumpEventQueue();
      expect(store.written?.sport, SportFilter.football);
    });
  });

  test('refresh keeps visible content and updates it', () async {
    final repo = FakeHomeRepository()..nearby = <Tournament>[tournament('a')];
    final c = _controller(repo);
    addTearDown(c.dispose);
    await _settle(c);

    repo.nearby = <Tournament>[tournament('b')];
    final statuses = <SectionStatus>[];
    c.nearby.addListener(() => statuses.add(c.nearby.value.status));
    await c.refresh();
    expect(statuses, isNot(contains(SectionStatus.loading)));
    expect(c.nearby.value.items.single.id, 'b');
  });
}
