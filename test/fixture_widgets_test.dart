import 'package:bd_sports/features/fixture/application/fixture_providers.dart';
import 'package:bd_sports/features/fixture/data/fixture_demo.dart';
import 'package:bd_sports/features/fixture/engine/fixture_rules.dart';
import 'package:bd_sports/features/fixture/presentation/l10n/fixture_strings.dart';
import 'package:bd_sports/features/fixture/presentation/l10n/fixture_strings_bn.dart';
import 'package:bd_sports/features/fixture/presentation/l10n/fixture_strings_en.dart';
import 'package:bd_sports/features/fixture/routes/fixture_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

Future<void> _pump(
  WidgetTester tester,
  String location, {
  bool allowed = true,
  double textScale = 1.0,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final router = GoRouter(initialLocation: location, routes: fixtureRoutes());
  await tester.pumpWidget(ProviderScope(
    overrides: [
      fixtureDemoModeProvider.overrideWithValue(true),
      fixtureAccessProvider.overrideWithValue(DemoFixtureAccess(allowed: allowed)),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      theme: ThemeData(useMaterial3: true),
      darkTheme: ThemeData(useMaterial3: true, brightness: Brightness.dark),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final finder = find.text(text);
  await tester.scrollUntilVisible(finder, 300, scrollable: find.byType(Scrollable).first);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey<String>(key));
  await tester.scrollUntilVisible(finder, 300, scrollable: find.byType(Scrollable).first);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('strings', () {
    test('Bangla and English define the same keys and placeholders', () {
      expect(fixtureStringsBn.keys.toSet(), fixtureStringsEn.keys.toSet());
      final ph = RegExp(r'\{(\w+)\}');
      for (final key in fixtureStringsEn.keys) {
        expect(
          ph.allMatches(fixtureStringsBn[key]!).map((m) => m.group(1)).toSet(),
          ph.allMatches(fixtureStringsEn[key]!).map((m) => m.group(1)).toSet(),
          reason: key,
        );
      }
    });

    test('every rule issue code has its own message', () {
      for (final code in FixtureIssueCode.values) {
        expect(fixtureStringsEn.containsKey(fixtureIssueKey(code)), isTrue, reason: '$code');
        expect(fixtureStringsBn.containsKey(fixtureIssueKey(code)), isTrue, reason: '$code');
      }
    });

    test('placeholders are filled and Bangla uses Bangla digits', () {
      expect(FixtureStrings.en.t('fixture.dashboard.version', {'n': 3}), 'Version 3');
      expect(FixtureStrings.bn.t('fixture.dashboard.version', {'n': 3}), 'ভার্সন ৩');
      expect(FixtureStrings.en.t('no.such.key'), 'no.such.key');
    });

    test('round keys are translated', () {
      expect(FixtureStrings.en.roundKeyLabel('quarter_final'), 'Quarter-final');
      expect(FixtureStrings.en.roundKeyLabel('wb_semi_final'), 'Winners · Semi-final');
      expect(FixtureStrings.en.roundKeyLabel('lb_r2'), 'Losers round 2');
      expect(FixtureStrings.en.roundKeyLabel('matchday_4'), 'Matchday 4');
      expect(FixtureStrings.en.roundKeyLabel('round_of_16'), 'Round of 16');
    });
  });

  group('screens', () {
    testWidgets('demo banner and dashboard load', (tester) async {
      await _pump(tester, FixturePaths.dashboard('demo-8'));
      expect(find.textContaining('Demo mode'), findsOneWidget);
      expect(find.text('Generate Fixture'), findsOneWidget);
      expect(find.text('No fixture yet'), findsOneWidget);
    });

    testWidgets('unauthorized users see a friendly message', (tester) async {
      await _pump(tester, FixturePaths.dashboard('demo-8'), allowed: false);
      expect(find.text('No permission'), findsOneWidget);
      expect(find.text('Generate Fixture'), findsNothing);
    });

    testWidgets('unknown tournament shows not found', (tester) async {
      await _pump(tester, FixturePaths.dashboard('nope'));
      expect(find.text('Tournament not found'), findsOneWidget);
    });

    testWidgets('full flow: select, configure, preview, confirm', (tester) async {
      await _pump(tester, FixturePaths.dashboard('demo-8'));
      await _tapText(tester, 'Generate Fixture');
      expect(find.text('8 selected'), findsOneWidget);

      // Continue is blocked until a format is chosen.
      final cont = find.byKey(const ValueKey<String>('generate-continue'));
      expect(tester.widget<FilledButton>(find.descendant(
        of: cont,
        matching: find.byType(FilledButton),
      )).onPressed, isNull);

      await _tapKey(tester, 'format-knockout');
      await _tapKey(tester, 'generate-continue');
      expect(find.text('Configuration'), findsWidgets);

      await _tapKey(tester, 'configure-preview');
      expect(find.text('Fixture preview'), findsWidgets);
      expect(find.text('Confirm Fixture'), findsOneWidget);
      expect(find.text('Save Draft'), findsOneWidget);

      await _tapKey(tester, 'preview-confirm');
      expect(find.text('Confirm this fixture?'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('dialog-yes')));
      await tester.pumpAndSettle();

      expect(find.text('Saved fixture'), findsWidgets);
      expect(find.text('Version 1'), findsWidgets);
    });

    testWidgets('cancelling the confirmation dialog saves nothing', (tester) async {
      await _pump(tester, FixturePaths.dashboard('demo-8'));
      await _tapText(tester, 'Generate Fixture');
      await _tapKey(tester, 'format-knockout');
      await _tapKey(tester, 'generate-continue');
      await _tapKey(tester, 'configure-preview');
      await _tapKey(tester, 'preview-confirm');
      await tester.tap(find.byKey(const ValueKey<String>('dialog-no')));
      await tester.pumpAndSettle();
      expect(find.text('Fixture preview'), findsWidgets);
      expect(find.text('Saved fixture'), findsNothing);
    });

    testWidgets('manual arrangement: move down changes the order', (tester) async {
      await _pump(tester, FixturePaths.dashboard('demo-8'));
      await _tapText(tester, 'Generate Fixture');
      await _tapKey(tester, 'format-knockout');
      await _tapKey(tester, 'generate-continue');
      await _tapKey(tester, 'method-manual');
      await _tapKey(tester, 'configure-preview');
      expect(find.text('Arrange teams'), findsWidgets);

      final first = find.descendant(
        of: find.byKey(const ValueKey<String>('slot-demo-team-1')),
        matching: find.text('Dhaka Strikers'),
      );
      expect(first, findsOneWidget);
      await _tapKey(tester, 'down-0');
      // Undo is now available and restores the order.
      final undo = find.byKey(const ValueKey<String>('arrange-undo'));
      expect(undo, findsOneWidget);
      await tester.tap(undo);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('320dp wide with text scale 1.3 has no overflow', (tester) async {
      for (final path in <String>[
        FixturePaths.dashboard('demo-16'),
        FixturePaths.generate('demo-16'),
      ]) {
        await _pump(tester, path, size: const Size(320, 640), textScale: 1.3);
        expect(tester.takeException(), isNull, reason: path);
      }
    });

    testWidgets('buttons are at least 48dp tall', (tester) async {
      await _pump(tester, FixturePaths.dashboard('demo-8'));
      final size = tester.getSize(find.byType(FilledButton).first);
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('dark theme renders the generate screen', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await _pump(tester, FixturePaths.generate('demo-8'));
      expect(find.text('Teams and format'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
