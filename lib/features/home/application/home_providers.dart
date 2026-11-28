import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/current_user_provider.dart';
import '../../../core/storage/shared_preferences_provider.dart';
import '../../../core/tournament/tournament_repository.dart';
import '../data/local_home_repository.dart';
import '../domain/location.dart';
import '../domain/sport.dart';
import 'home_controller.dart';
import 'home_filters.dart';

/// Remembers the sport and the location the person chose on Home.
class PrefsHomeFilterStore implements HomeFilterStore {
  PrefsHomeFilterStore(this._prefs);

  final SharedPreferences _prefs;

  static const String _sportKey = 'home_sport_v1';
  static const String _scopeKey = 'home_scope_v1';

  @override
  Future<HomeFilters?> read() async {
    final sportName = _prefs.getString(_sportKey);
    final scopeName = _prefs.getString(_scopeKey);
    if (sportName == null && scopeName == null) {
      return null;
    }
    SportFilter sport = SportFilter.all;
    for (final value in SportFilter.values) {
      if (value.name == sportName) sport = value;
    }
    LocationScope scope = LocationScope.nearby;
    for (final value in LocationScope.values) {
      if (value.name == scopeName) scope = value;
    }
    return HomeFilters(sport: sport, scope: scope);
  }

  @override
  Future<void> write(HomeFilters filters) async {
    await _prefs.setString(_sportKey, filters.sport.name);
    await _prefs.setString(_scopeKey, filters.scope.name);
  }
}

/// One controller for the whole app, so the chosen sport and location survive moving
/// between tabs. It reloads when the person or the saved tournaments change.
final homeControllerProvider = Provider<HomeController>((ref) {
  final controller = HomeController(
    repository: ref.watch(homeRepositoryProvider),
    store: PrefsHomeFilterStore(ref.watch(sharedPreferencesProvider)),
  );
  ref.onDispose(controller.dispose);
  ref.listen(myTournamentsProvider, (_, __) => unawaited(controller.refresh()));
  ref.listen(currentUserProvider, (_, __) => unawaited(controller.refresh()));
  return controller;
});
