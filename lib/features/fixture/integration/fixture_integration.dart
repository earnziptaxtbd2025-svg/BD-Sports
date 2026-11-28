import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/fixture_providers.dart';
import '../data/fixture_ports.dart';
import '../presentation/l10n/fixture_strings.dart';
import '../routes/fixture_route_paths.dart';

/// Everything the host app has to hand over, as plain closures, so no
/// project-specific class (AccessPolicy, Env, AppStrings) is guessed here.
///
/// ```dart
/// ProviderScope(
///   overrides: fixtureOverrides(
///     store: SharedPrefsKeyValueStore(prefs),
///     remote: SupabaseFixtureRepository(client),
///     access: FixtureAccessAdapter(
///       currentUserId: () => session.userId,
///       canManage: (tournamentId) => accessPolicy.canManageFixture(tournamentId),
///     ),
///     demoMode: Env.devToolsEnabled,
///   ),
///   child: const App(),
/// )
/// ```
List<Override> fixtureOverrides({
  required KeyValueStore store,
  required FixtureRemote remote,
  required FixtureAccess access,
  bool demoMode = false,
}) {
  if (demoMode) {
    // Demo mode uses the in-memory providers; production backends are ignored
    // so fake demo data can never be written to real tables.
    return <Override>[fixtureDemoModeProvider.overrideWithValue(true)];
  }
  return <Override>[
    fixtureDemoModeProvider.overrideWithValue(false),
    fixtureKeyValueStoreProvider.overrideWithValue(store),
    fixtureRemoteProvider.overrideWithValue(remote),
    fixtureAccessProvider.overrideWithValue(access),
  ];
}

/// Bridges the host app's access policy (AccessPolicy / role checks) to Step 1.8.
class FixtureAccessAdapter implements FixtureAccess {
  FixtureAccessAdapter({
    required String? Function() currentUserId,
    required Future<bool> Function(String tournamentId) canManage,
  })  : _currentUserId = currentUserId,
        _canManage = canManage;

  final String? Function() _currentUserId;
  final Future<bool> Function(String tournamentId) _canManage;

  @override
  String? get currentUserId => _currentUserId();

  @override
  Future<bool> canManage(String tournamentId) async {
    if (_currentUserId() == null) return false;
    try {
      return await _canManage(tournamentId);
    } on Object {
      return false; // fail closed
    }
  }
}

/// One entry of the app's screen registry.
class FixtureScreenEntry {
  const FixtureScreenEntry(this.id, this.path, this.titleKey);

  final String id;
  final String path;
  final String titleKey;
}

/// Screen IDs, paths and title string keys, ready to register.
const List<FixtureScreenEntry> fixtureScreenRegistry = <FixtureScreenEntry>[
  FixtureScreenEntry(FixtureScreenIds.select, FixturePaths.select, 'fixture.tournaments.title'),
  FixtureScreenEntry(FixtureScreenIds.dashboard, FixturePaths.dashboardPattern, 'fixture.dashboard.title'),
  FixtureScreenEntry(FixtureScreenIds.generate, FixturePaths.generatePattern, 'fixture.select.title'),
  FixtureScreenEntry(FixtureScreenIds.configure, FixturePaths.configurePattern, 'fixture.config.title'),
  FixtureScreenEntry(FixtureScreenIds.arrange, FixturePaths.arrangePattern, 'fixture.arrange.title'),
  FixtureScreenEntry(FixtureScreenIds.preview, FixturePaths.previewPattern, 'fixture.preview.title'),
  FixtureScreenEntry(FixtureScreenIds.view, FixturePaths.viewPattern, 'fixture.view.title'),
];

/// For the app-wide `debugAllTexts` check (both languages).
Map<String, String> fixtureDebugAllTexts() => <String, String>{
      for (final e in FixtureStrings.debugAllTexts(bangla: false).entries) 'en.${e.key}': e.value,
      for (final e in FixtureStrings.debugAllTexts().entries) 'bn.${e.key}': e.value,
    };
