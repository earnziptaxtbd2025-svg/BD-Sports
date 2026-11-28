import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../storage/shared_preferences_provider.dart';
import 'status_change.dart';
import 'tournament_status.dart';

/// Local copy of the status and its history (offline first).
class TournamentStatusStore {
  TournamentStatusStore(this._prefs);

  static const int maxHistory = 50;

  final SharedPreferences _prefs;
  final StreamController<String> _changes =
      StreamController<String>.broadcast(sync: true);

  /// Emits the tournament id whenever its status or history changes.
  Stream<String> get changes => _changes.stream;

  static String statusKey(String id) => 'tournament_status_v1_$id';
  static String historyKey(String id) => 'tournament_status_history_v1_$id';

  TournamentStatus? status(String id) {
    try {
      return TournamentStatus.tryFromCode(_prefs.getString(statusKey(id)));
    } catch (_) {
      return null;
    }
  }

  Future<void> setStatus(String id, TournamentStatus s) async {
    await _prefs.setString(statusKey(id), s.code);
    _notify(id);
  }

  /// Newest first. Damaged lines are skipped.
  List<StatusChange> history(String id) {
    List<String>? raw;
    try {
      raw = _prefs.getStringList(historyKey(id));
    } catch (_) {
      raw = null;
    }
    if (raw == null) return const <StatusChange>[];
    final result = <StatusChange>[];
    for (final line in raw) {
      try {
        final change = StatusChange.fromJson(jsonDecode(line));
        if (change != null) result.add(change);
      } catch (_) {
        // Skip damaged line.
      }
    }
    return result;
  }

  Future<void> addChange(StatusChange c) async {
    final next = <StatusChange>[c, ...history(c.tournamentId)]
        .take(maxHistory)
        .toList();
    await _prefs.setStringList(
      historyKey(c.tournamentId),
      next.map((e) => jsonEncode(e.toJson())).toList(),
    );
    _notify(c.tournamentId);
  }

  void _notify(String id) {
    if (!_changes.isClosed) _changes.add(id);
  }

  void dispose() => _changes.close();
}

final tournamentStatusStoreProvider = Provider<TournamentStatusStore>((ref) {
  final store = TournamentStatusStore(ref.watch(sharedPreferencesProvider));
  ref.onDispose(store.dispose);
  return store;
});
