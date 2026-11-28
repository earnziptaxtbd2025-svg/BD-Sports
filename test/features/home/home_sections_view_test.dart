import 'dart:async';

import 'package:bd_sports/features/home/home.dart';
import 'package:bd_sports/features/home/presentation/widgets/section_block.dart'
    show PulseGroup;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

/// The Home sections need a scrolling parent, like the Home tab gives them.
Widget _host({
  required HomeController controller,
  required ValueChanged<Tournament> onTournamentTap,
  VoidCallback? onSetLocation,
}) =>
    Scaffold(
      body: SingleChildScrollView(
        child: HomeSectionsView(
          controller: controller,
          onTournamentTap: onTournamentTap,
          onSetLocation: onSetLocation,
        ),
      ),
    );

// 2026-11-22 10:00Z == 16:00 in Bangladesh.
final DateTime _now = DateTime.utc(2026, 11, 22, 10);

FakeHomeRepository _populatedRepo() {
  return FakeHomeRepository()
    ..featured = <Tournament>[
      tournament(
        'f',
        name: 'Featured Cup',
        featured: true,
        organizer: 'BD Sports Club',
        startDate: DateTime.utc(2026, 12, 5),
      ),
    ]
    ..nearby = <Tournament>[
      tournament(
        'n',
        name: 'Nearby Cup',
        startDate: DateTime.utc(2026, 12, 1),
        organizer: 'Local Club',
      ),
    ]
    ..newest = <Tournament>[
      tournament(
        'w',
        name: 'Fresh Cup',
        sport: Sport.cricket,
        createdAt: DateTime.utc(2026, 11, 20),
      ),
    ]
    ..upcoming = <Tournament>[
      tournament('u', name: 'Soon Cup', startDate: DateTime.utc(2026, 12, 10)),
    ]
    ..popular = <Tournament>[
      tournament('p', name: 'Popular Cup', teams: 24),
    ]
    ..matchList = <MatchSummary>[
      match(
        'm1',
        DateTime.utc(2026, 11, 22, 12),
        teamA: 'Dhaka Strikers',
        teamB: 'Chattogram Kings',
        tournamentName: 'Capital League',
        venue: 'Bangabandhu Stadium',
      ),
      match(
        'm2',
        DateTime.utc(2026, 11, 23, 5),
        sport: Sport.cricket,
        teamA: 'Sylhet Tigers',
        teamB: 'Khulna Bulls',
        tournamentName: 'Premier T20',
      ),
    ];
}

Future<HomeController> _pump(
  WidgetTester tester,
  FakeHomeRepository repo, {
  Locale locale = const Locale('en'),
  Size size = const Size(412, 4200),
  ValueChanged<Tournament>? onTournamentTap,
  VoidCallback? onSetLocation,
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final controller = HomeController(
    repository: repo,
    clock: () => _now,
    debounce: Duration.zero,
  );
  addTearDown(controller.dispose);

  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      supportedLocales: const <Locale>[Locale('en'), Locale('bn')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: _host(
        controller: controller,
        onTournamentTap: onTournamentTap ?? (_) {},
        onSetLocation: onSetLocation,
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return controller;
}

void main() {
  testWidgets('shows skeletons while loading, then the content', (tester) async {
    final gate = Completer<void>();
    final repo = _populatedRepo()..nearbyGate = gate.future;
    await _pump(tester, repo, settle: false);
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(PulseGroup), findsWidgets);
    expect(find.text('Nearby Cup'), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Nearby Cup'), findsOneWidget);
  });

  testWidgets('renders every section with English titles', (tester) async {
    await _pump(tester, _populatedRepo());

    expect(find.text('Featured Tournament'), findsOneWidget);
    expect(find.text("Today's Matches"), findsOneWidget);
    expect(find.text("Tomorrow's Matches"), findsOneWidget);
    expect(find.text('Nearby Tournaments'), findsOneWidget);
    expect(find.text('New Tournaments'), findsOneWidget);
    expect(find.text('Upcoming Tournaments'), findsOneWidget);
    expect(find.text('Popular Tournaments'), findsOneWidget);

    expect(find.text('Featured Cup'), findsOneWidget);
    expect(find.text('Dhaka Strikers'), findsOneWidget);
    expect(find.text('Sylhet Tigers'), findsOneWidget);
    expect(find.text('Fresh Cup'), findsOneWidget);
    expect(find.text('Soon Cup'), findsOneWidget);
    expect(find.text('Popular Cup'), findsOneWidget);
    expect(find.text('View Details'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders Bangla titles and Bangla digits', (tester) async {
    await _pump(tester, _populatedRepo(), locale: const Locale('bn'));

    expect(find.text('ফিচার্ড টুর্নামেন্ট'), findsOneWidget);
    expect(find.text('আজকের ম্যাচ'), findsOneWidget);
    expect(find.text('আগামীকালের ম্যাচ'), findsOneWidget);
    expect(find.text('আশপাশের টুর্নামেন্ট'), findsOneWidget);
    expect(find.text('নতুন টুর্নামেন্ট'), findsOneWidget);
    expect(find.text('আসন্ন টুর্নামেন্ট'), findsOneWidget);
    expect(find.text('জনপ্রিয় টুর্নামেন্ট'), findsOneWidget);
    expect(find.text('বিস্তারিত দেখুন'), findsOneWidget);
    expect(find.textContaining('১ ডিসেম্বর ২০২৬'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hides the featured section when nothing is featured', (tester) async {
    final repo = _populatedRepo()..featured = <Tournament>[];
    await _pump(tester, repo);
    expect(find.text('Featured Tournament'), findsNothing);
    expect(find.text('View Details'), findsNothing);
  });

  testWidgets('hides Popular when the backend has no popularity signal', (tester) async {
    final repo = _populatedRepo()..popularSupported = false;
    await _pump(tester, repo);
    expect(find.text('Popular Tournaments'), findsNothing);
    expect(find.text('Popular Cup'), findsNothing);
  });

  testWidgets('shows real team counts only when provided', (tester) async {
    await _pump(tester, _populatedRepo());
    expect(find.text('24 teams'), findsOneWidget);
  });

  testWidgets('shows professional empty states', (tester) async {
    final repo = FakeHomeRepository();
    await _pump(tester, repo);
    expect(find.text('No matches scheduled today'), findsOneWidget);
    expect(find.text('No matches scheduled tomorrow'), findsOneWidget);
    expect(find.text('No new tournaments yet'), findsOneWidget);
    expect(find.text('No upcoming tournaments'), findsOneWidget);
    expect(find.text('No tournaments found right now'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failed section shows a friendly error and retry works', (tester) async {
    final repo = _populatedRepo()
      ..nearbyError = const HomeDataException(HomeFailureKind.server);
    await _pump(tester, repo);

    expect(
      find.text('Server problem. Please try again shortly.'),
      findsOneWidget,
    );
    expect(find.text('Fresh Cup'), findsOneWidget, reason: 'other sections still work');
    expect(find.textContaining('Exception'), findsNothing);

    repo.nearbyError = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Nearby Cup'), findsOneWidget);
  });

  testWidgets('offline failures show the connection banner', (tester) async {
    final repo = _populatedRepo()
      ..nearbyError = const HomeDataException(HomeFailureKind.offline);
    await _pump(tester, repo);
    expect(
      find.text('No internet connection. Some sections could not load.'),
      findsOneWidget,
    );
  });

  testWidgets('tapping a tournament opens its details callback', (tester) async {
    Tournament? opened;
    await _pump(tester, _populatedRepo(), onTournamentTap: (t) => opened = t);

    await tester.tap(find.text('Nearby Cup'));
    await tester.pump();
    expect(opened?.id, 'n');

    await tester.tap(find.text('View Details'));
    await tester.pump();
    expect(opened?.id, 'f');
  });

  testWidgets('football and cricket categories update the content', (tester) async {
    final repo = _populatedRepo();
    final controller = await _pump(tester, repo);
    expect(find.text('Fresh Cup'), findsOneWidget); // cricket
    expect(find.text('Nearby Cup'), findsOneWidget); // football

    await tester.tap(find.byKey(const Key('home.sport.cricket')));
    await tester.pumpAndSettle();
    expect(controller.filters.value.sport, SportFilter.cricket);
    expect(repo.lastNearbySport, Sport.cricket);
    expect(find.text('Nearby Cup'), findsNothing);
    expect(find.text('Sylhet Tigers'), findsOneWidget);
    expect(find.text('Dhaka Strikers'), findsNothing);

    await tester.tap(find.byKey(const Key('home.sport.football')));
    await tester.pumpAndSettle();
    expect(repo.lastNearbySport, Sport.football);
    expect(find.text('Nearby Cup'), findsOneWidget);
    expect(find.text('Dhaka Strikers'), findsOneWidget);
    expect(find.text('Sylhet Tigers'), findsNothing);
  });

  testWidgets('location selector changes the location-driven section', (tester) async {
    final repo = _populatedRepo();
    final controller = await _pump(tester, repo);
    expect(find.text('Nearby · Dhanmondi'), findsOneWidget);

    await tester.tap(find.byKey(const Key('home.locationSelector')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home.location.union')), findsOneWidget);
    expect(find.byKey(const Key('home.location.country')), findsOneWidget);

    await tester.tap(find.byKey(const Key('home.location.district')));
    await tester.pumpAndSettle();
    expect(controller.location.value.scope, LocationScope.district);
    expect(find.text('District · Dhaka'), findsOneWidget);
    expect(find.text('Tournaments in Dhaka'), findsOneWidget);
    expect(repo.lastNearbyQuery?.level, AreaLevel.district);

    await tester.tap(find.byKey(const Key('home.locationSelector')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home.location.country')));
    await tester.pumpAndSettle();
    expect(find.text('All Bangladesh'), findsWidgets);
    expect(repo.lastNearbyQuery, LocationQuery.nationwide);
  });

  testWidgets('missing profile location is explained, never faked', (tester) async {
    final repo = _populatedRepo()
      ..viewer = const HomeViewer(
        user: HomeUser(displayName: 'Rafi'),
        location: UserLocationProfile(district: AreaRef(id: 'd1', name: 'Dhaka')),
      );
    final controller = await _pump(tester, repo, onSetLocation: () {});

    await tester.tap(find.byKey(const Key('home.locationSelector')));
    await tester.pumpAndSettle();
    expect(find.text('Not set in your profile'), findsWidgets);
    await tester.tap(find.byKey(const Key('home.location.union')));
    await tester.pumpAndSettle();

    expect(controller.nearby.value.status, SectionStatus.needsLocation);
    expect(find.text('Show All Bangladesh'), findsOneWidget);
    expect(find.text('Set my location'), findsOneWidget);
    expect(find.text('Nearby Cup'), findsNothing);

    await tester.tap(find.text('Show All Bangladesh'));
    await tester.pumpAndSettle();
    expect(controller.location.value.scope, LocationScope.country);
    expect(find.text('Nearby Cup'), findsOneWidget);
  });

  testWidgets('guest sees All Bangladesh as the location', (tester) async {
    final repo = _populatedRepo()..viewer = HomeViewer.guest;
    await _pump(tester, repo);
    expect(find.text('All Bangladesh'), findsOneWidget);
  });

  testWidgets('missing or broken poster images fall back gracefully', (tester) async {
    final repo = _populatedRepo()
      ..nearby = <Tournament>[
        tournament('a', name: 'No Poster Cup'),
        tournament('b', name: 'Bad Url Cup', posterUrl: 'not a url'),
        tournament(
          'c',
          name: 'Broken Image Cup',
          posterUrl: 'https://invalid.example/poster.png',
        ),
      ];
    await _pump(tester, repo);
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('No Poster Cup'), findsOneWidget);
    expect(find.text('Bad Url Cup'), findsOneWidget);
    expect(find.text('Broken Image Cup'), findsOneWidget);
    expect(find.byIcon(Icons.emoji_events_rounded), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('optional tournament fields may all be missing', (tester) async {
    final repo = _populatedRepo()
      ..nearby = <Tournament>[
        tournament(
          'x',
          name: 'Bare Cup',
          location: null,
          registration: RegistrationStatus.unknown,
        ),
      ];
    await _pump(tester, repo);
    expect(find.text('Bare Cup'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in const <Size>[
    Size(320, 568),
    Size(360, 640),
    Size(412, 915),
    Size(800, 1280),
  ]) {
    for (final locale in const <Locale>[Locale('en'), Locale('bn')]) {
      testWidgets(
        'no overflow at ${size.width.toInt()}x${size.height.toInt()} (${locale.languageCode})',
        (tester) async {
          final repo = _populatedRepo()
            ..nearby = <Tournament>[
              tournament(
                'long',
                name: 'A very long tournament name that must wrap or ellipsize safely',
                organizer: 'An organizer with a rather long name Association',
                location: 'A very long location label, Some Upazila, Some District',
                startDate: DateTime.utc(2026, 12, 1),
              ),
            ];
          await _pump(tester, repo, locale: locale, size: size);

          // Walk the whole page so lazily built sections are laid out too.
          final scrollable = find.byType(SingleChildScrollView);
          for (var i = 0; i < 12; i++) {
            await tester.drag(scrollable, Offset(0, -size.height * 0.7));
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('large system text scale does not overflow', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = HomeController(
      repository: _populatedRepo(),
      clock: () => _now,
      debounce: Duration.zero,
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        supportedLocales: const <Locale>[Locale('en'), Locale('bn')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(2.0),
          ),
          child: child!,
        ),
        home: _host(controller: controller, onTournamentTap: (_) {}),
      ),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < 12; i++) {
      await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -450));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
  });
}
