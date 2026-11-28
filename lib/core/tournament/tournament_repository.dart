import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/current_user_provider.dart';
import '../storage/shared_preferences_provider.dart';
import 'tournament.dart';
import 'tournament_enums.dart';
import 'tournament_status_store.dart';

/// Where tournaments are kept. The screens only know this contract, so the real
/// server can replace the phone storage later without changing any screen.
abstract interface class TournamentRepository {
  /// Saves the tournament (and the given pictures). Saving the same id again replaces it.
  Future<void> save(
    Tournament tournament, {
    Map<TournamentPhotoKind, Uint8List>? photos,
  });

  Tournament? byId(String id);

  /// Tournaments made by [organizerId], newest first.
  List<Tournament> listByOrganizer(String organizerId);

  /// Every tournament kept by this repository (on the phone for now, on the server
  /// later). The Home page (Step 1.5) uses it and shows only the public ones.
  List<Tournament> listAll();

  Uint8List? photo(String id, TournamentPhotoKind kind);
}

/// Keeps tournaments on the phone, so creating one works without internet.
class LocalTournamentRepository implements TournamentRepository {
  LocalTournamentRepository(this._prefs);

  final SharedPreferences _prefs;

  static const String _indexKey = 'tournament_index_v1';

  /// A picture larger than this is not kept (the pickers already shrink pictures).
  static const int maxPhotoBytes = 400 * 1024;

  static String _key(String id) => 'tournament_v1_$id';

  static String _photoKey(String id, TournamentPhotoKind kind) =>
      'tournament_photo_v1_${id}_${kind.name}';

  List<String> _ids() => _prefs.getStringList(_indexKey) ?? const <String>[];

  @override
  Future<void> save(
    Tournament tournament, {
    Map<TournamentPhotoKind, Uint8List>? photos,
  }) async {
    final Map<TournamentPhotoKind, Uint8List> files =
        photos ?? const <TournamentPhotoKind, Uint8List>{};
    for (final MapEntry<TournamentPhotoKind, Uint8List> entry in files.entries) {
      await _prefs.setString(
        _photoKey(tournament.id, entry.key),
        base64Encode(entry.value),
      );
    }
    await _prefs.setString(_key(tournament.id), jsonEncode(tournament.toJson()));

    final List<String> ids = _ids();
    if (!ids.contains(tournament.id)) {
      await _prefs.setStringList(_indexKey, <String>[...ids, tournament.id]);
    }
  }

  @override
  Tournament? byId(String id) {
    final String? raw = _prefs.getString(_key(id));
    if (raw == null) {
      return null;
    }
    try {
      final Tournament? saved = Tournament.fromJson(jsonDecode(raw));
      if (saved == null) {
        return null;
      }
      // Status changes (Step 1.4) are kept by the status store, so they win.
      final TournamentStatus? live = TournamentStatus.tryFromCode(
        _prefs.getString(TournamentStatusStore.statusKey(id)),
      );
      return live == null || live == saved.status
          ? saved
          : saved.copyWith(status: live);
    } catch (_) {
      return null;
    }
  }

  @override
  List<Tournament> listByOrganizer(String organizerId) {
    final List<Tournament> result = <Tournament>[];
    for (final String id in _ids()) {
      final Tournament? tournament = byId(id);
      if (tournament != null && tournament.organizerId == organizerId) {
        result.add(tournament);
      }
    }
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  @override
  List<Tournament> listAll() {
    final List<Tournament> result = <Tournament>[];
    for (final String id in _ids()) {
      final Tournament? tournament = byId(id);
      if (tournament != null) {
        result.add(tournament);
      }
    }
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  @override
  Uint8List? photo(String id, TournamentPhotoKind kind) {
    final String? raw = _prefs.getString(_photoKey(id, kind));
    if (raw == null) {
      return null;
    }
    try {
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }
}

final tournamentRepositoryProvider = Provider<TournamentRepository>(
  (ref) => LocalTournamentRepository(ref.watch(sharedPreferencesProvider)),
);

/// The tournaments the signed-in person made. Changes when the person changes.
class MyTournamentsNotifier extends Notifier<List<Tournament>> {
  @override
  List<Tournament> build() {
    final String? id = ref.watch(currentUserProvider.select((user) => user?.id));
    // A status change (Step 1.4) updates the list too.
    final store = ref.watch(tournamentStatusStoreProvider);
    final sub = store.changes.listen((_) => refresh());
    ref.onDispose(sub.cancel);
    return _load(id);
  }

  List<Tournament> _load(String? id) {
    if (id == null) {
      return const <Tournament>[];
    }
    return ref.read(tournamentRepositoryProvider).listByOrganizer(id);
  }

  void refresh() {
    state = _load(ref.read(currentUserProvider)?.id);
  }
}

final myTournamentsProvider =
    NotifierProvider<MyTournamentsNotifier, List<Tournament>>(
  MyTournamentsNotifier.new,
);
