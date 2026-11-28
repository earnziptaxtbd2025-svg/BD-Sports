import 'package:bd_sports/core/theme/app_theme.dart';
import 'package:bd_sports/core/widgets/neon_button.dart';
import 'package:bd_sports/features/search/application/search_providers.dart';
import 'package:bd_sports/features/search/data/search_location_source.dart';
import 'package:bd_sports/features/search/data/search_repository.dart';
import 'package:bd_sports/features/search/domain/search_filters.dart';
import 'package:bd_sports/features/search/domain/search_models.dart';
import 'package:bd_sports/features/search/presentation/result_cards.dart';
import 'package:bd_sports/features/search/presentation/search_filter_sheet.dart';
import 'package:bd_sports/features/search/presentation/search_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repo implements SearchRepository {
  final List<SearchRequest> calls = [];
  Future<SearchPageResult<TournamentSearchItem>> Function(SearchRequest)
      handler = (r) async => const SearchPageResult(
            items: [
              TournamentSearchItem(
                id: '1',
                name: 'Savar Premier Cup',
                statusCode: 'registration_open',
                sport: 'football',
                entryFee: 0,
                villageName: 'Ashulia',
                groundName: 'Bir Uttam Field',
              ),
            ],
            hasMore: false,
          );

  @override
  Future<SearchPageResult<TournamentSearchItem>> searchTournaments(
    SearchRequest request,
  ) {
    calls.add(request);
    return handler(request);
  }

  @override
  Future<SearchPageResult<TeamSearchItem>> searchTeams(SearchRequest request) async =>
      const SearchPageResult(items: [], hasMore: false);
}

class _Locations implements SearchLocationSource {
  @override
  Future<List<LocationOption>> children(
    LocationLevel level,
    String? parentId,
  ) async {
    if (level == LocationLevel.division) {
      return const [LocationOption(id: 'div1', nameBn: 'ঢাকা', nameEn: 'Dhaka')];
    }
    return const [];
  }
}

Widget _app(
  Widget home, {
  required _Repo repo,
  Locale locale = const Locale('en'),
  double scale = 1.0,
}) {
  return ProviderScope(
    overrides: [
      searchRepositoryProvider.overrideWithValue(repo),
      searchDebounceProvider.overrideWithValue(const Duration(milliseconds: 10)),
      searchLocationSourceProvider.overrideWithValue(_Locations()),
    ],
    child: MaterialApp(
      theme: AppTheme.dark(),
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('bn')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: home,
    ),
  );
}

void _size(WidgetTester tester, {double width = 400, double height = 900}) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('initial state shows the guidance text', (tester) async {
    _size(tester);
    await tester.pumpWidget(_app(const SearchPage(), repo: _Repo()));
    await tester.pump();
    expect(find.text('Find sports tournaments near your area'), findsOneWidget);
    expect(find.text('Search tournaments, teams, villages or grounds'),
        findsOneWidget);
  });

  testWidgets('Bangla placeholder', (tester) async {
    _size(tester);
    await tester.pumpWidget(
      _app(const SearchPage(), repo: _Repo(), locale: const Locale('bn')),
    );
    await tester.pump();
    expect(find.text('টুর্নামেন্ট, দল, গ্রাম বা মাঠ খুঁজুন'), findsOneWidget);
  });

  testWidgets('typing shows a result card', (tester) async {
    _size(tester);
    final repo = _Repo();
    await tester.pumpWidget(_app(const SearchPage(), repo: repo));
    await tester.enterText(find.byType(TextField), 'cup');
    await _settle(tester);
    expect(repo.calls.length, 1);
    expect(find.text('Savar Premier Cup'), findsOneWidget);
    expect(find.text('Free'), findsOneWidget);
    expect(find.text('Bir Uttam Field'), findsOneWidget);
  });

  testWidgets('tapping a result calls the callback', (tester) async {
    _size(tester);
    TournamentSearchItem? opened;
    await tester.pumpWidget(
      _app(SearchPage(onOpenTournament: (i) => opened = i), repo: _Repo()),
    );
    await tester.enterText(find.byType(TextField), 'cup');
    await _settle(tester);
    await tester.tap(find.text('Savar Premier Cup'));
    await tester.pump();
    expect(opened?.id, '1');
  });

  testWidgets('empty state', (tester) async {
    _size(tester);
    final repo = _Repo()
      ..handler = (r) async => const SearchPageResult(items: [], hasMore: false);
    await tester.pumpWidget(_app(const SearchPage(), repo: repo));
    await tester.enterText(find.byType(TextField), 'zzz');
    await _settle(tester);
    expect(find.text('No results found. Try another name or area.'),
        findsOneWidget);
  });

  testWidgets('error state and retry', (tester) async {
    _size(tester);
    final repo = _Repo();
    var fail = true;
    final ok = repo.handler;
    repo.handler = (r) async {
      if (fail) throw const SearchException(SearchFailureKind.network);
      return ok(r);
    };
    await tester.pumpWidget(_app(const SearchPage(), repo: repo));
    await tester.enterText(find.byType(TextField), 'cup');
    await _settle(tester);
    expect(find.text('Could not reach the server.'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Try again'));
    await _settle(tester);
    expect(find.text('Savar Premier Cup'), findsOneWidget);
  });

  testWidgets('offline banner when results come from saved data', (tester) async {
    _size(tester);
    final repo = _Repo()
      ..handler = (r) async => const SearchPageResult(
            items: [
              TournamentSearchItem(id: '1', name: 'Saved Cup', statusCode: 'ongoing'),
            ],
            hasMore: false,
            fromCache: true,
          );
    await tester.pumpWidget(_app(const SearchPage(), repo: repo));
    await tester.enterText(find.byType(TextField), 'cup');
    await _settle(tester);
    expect(
      find.text('You are offline. Showing only results saved on this phone.'),
      findsOneWidget,
    );
    expect(find.text('Saved Cup'), findsOneWidget);
  });

  testWidgets('applying a filter shows a removable chip and searches',
      (tester) async {
    _size(tester);
    final repo = _Repo();
    await tester.pumpWidget(_app(const SearchPage(), repo: repo));
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    expect(find.text('Filters (0)'), findsOneWidget);
    await tester.tap(find.text('Free'));
    await tester.pump();
    await tester.tap(find.text('Apply'));
    await _settle(tester);
    expect(repo.calls.last.filters.fee, FeeFilter.free);
    expect(find.text('Free'), findsWidgets);
    // Remove the chip.
    await tester.tap(find.byIcon(Icons.close).first);
    await _settle(tester);
    expect(find.byIcon(Icons.close), findsNothing);
  });

  testWidgets('invalid date range blocks Apply and shows a message',
      (tester) async {
    _size(tester);
    final invalid = SearchFilters(
      startDate: DateTime(2026, 5, 10),
      endDate: DateTime(2026, 5, 1),
    );
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showSearchFilterSheet(
                context,
                initial: invalid,
                category: SearchCategory.tournaments,
              ),
              child: const Text('open'),
            ),
          ),
        ),
        repo: _Repo(),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('End date cannot be before start date.'), findsOneWidget);
    final apply = tester.widget<NeonButton>(find.widgetWithText(NeonButton, 'Apply'));
    expect(apply.onPressed, isNull);
  });

  testWidgets('location tiles follow the parent-child order', (tester) async {
    _size(tester);
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showSearchFilterSheet(
                context,
                initial: const SearchFilters(),
                category: SearchCategory.teams,
              ),
              child: const Text('open'),
            ),
          ),
        ),
        repo: _Repo(),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // Only the division can be chosen first.
    expect(find.text('Select the area above first'), findsNWidgets(4));
    await tester.tap(find.text('Select'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dhaka'));
    await tester.pumpAndSettle();
    expect(find.text('Dhaka'), findsOneWidget);
    expect(find.text('Select the area above first'), findsNWidgets(3));
  });

  testWidgets('long Bangla card at 320 dp and text scale 1.3 does not overflow',
      (tester) async {
    _size(tester, width: 320, height: 800);
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: SingleChildScrollView(
            child: TournamentResultCard(
              item: TournamentSearchItem(
                id: '1',
                name:
                    'আন্তঃইউনিয়ন গ্রামীণ যুব ফুটবল প্রতিযোগিতা ২০২৬ - দক্ষিণ অঞ্চল পর্ব',
                statusCode: 'registration_open',
                sport: 'football',
                entryFee: 1500,
                prizeTotal: 250000,
                villageName: 'দক্ষিণ চরমোহনপুর',
                areaName: 'সদর উপজেলা',
                groundName: 'বঙ্গবন্ধু স্মৃতি উচ্চ বিদ্যালয় খেলার মাঠ',
              ),
            ),
          ),
        ),
        repo: _Repo(),
        locale: const Locale('bn'),
        scale: 1.3,
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
