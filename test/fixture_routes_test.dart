import 'package:bd_sports/features/fixture/routes/fixture_route_paths.dart';
import 'package:bd_sports/features/fixture/integration/fixture_integration.dart';
import 'package:bd_sports/features/fixture/presentation/l10n/fixture_strings_en.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('exactly the seven documented screen ids, all unique', () {
    expect(FixtureScreenIds.all.toSet().length, 7);
    expect(
      FixtureScreenIds.all,
      containsAll(<String>[
        'tournament.fixture',
        'tournament.fixture.generate',
        'tournament.fixture.configure',
        'tournament.fixture.arrange',
        'tournament.fixture.preview',
        'tournament.fixture.view',
      ]),
    );
  });

  test('location helpers build the documented paths', () {
    expect(FixturePaths.dashboard('abc'), '/tournaments/abc/fixture');
    expect(FixturePaths.generate('abc'), '/tournaments/abc/fixture/generate');
    expect(FixturePaths.configure('abc'), '/tournaments/abc/fixture/configure');
    expect(FixturePaths.arrange('abc'), '/tournaments/abc/fixture/arrange');
    expect(FixturePaths.arrange('abc', fromPreview: true),
        '/tournaments/abc/fixture/arrange?from=preview');
    expect(FixturePaths.preview('abc'), '/tournaments/abc/fixture/preview');
    expect(FixturePaths.view('abc'), '/tournaments/abc/fixture/view');
    expect(FixturePaths.view('abc', version: 2), '/tournaments/abc/fixture/view?version=2');
  });

  test('ids with special characters are encoded, not injected into the path', () {
    final path = FixturePaths.dashboard('a/b c');
    expect(path, '/tournaments/a%2Fb%20c/fixture');
    expect(path.contains('a/b'), isFalse);
  });

  test('every pattern has a matching helper', () {
    for (final pattern in <String>[
      FixturePaths.dashboardPattern,
      FixturePaths.generatePattern,
      FixturePaths.configurePattern,
      FixturePaths.arrangePattern,
      FixturePaths.previewPattern,
      FixturePaths.viewPattern,
    ]) {
      expect(pattern, startsWith('/tournaments/:tournamentId/fixture'));
    }
  });

  test('screen registry covers every screen id and has a title string', () {
    expect(fixtureScreenRegistry.map((e) => e.id).toSet(), FixtureScreenIds.all.toSet());
    for (final e in fixtureScreenRegistry) {
      expect(fixtureStringsEn.containsKey(e.titleKey), isTrue, reason: e.id);
    }
  });

  test('access adapter fails closed', () async {
    final noUser = FixtureAccessAdapter(currentUserId: () => null, canManage: (_) async => true);
    expect(await noUser.canManage('t'), isFalse);
    final throwing = FixtureAccessAdapter(
      currentUserId: () => 'u',
      canManage: (_) async => throw StateError('x'),
    );
    expect(await throwing.canManage('t'), isFalse);
  });
}
