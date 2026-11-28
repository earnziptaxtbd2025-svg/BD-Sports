import 'dart:convert';

import 'fixture_data_models.dart';
import 'fixture_ports.dart';

/// Stores the organizer's unfinished fixture (selection, format, configuration,
/// arrangement, preview) on the device, one draft per tournament.
/// Damaged stored data is ignored and never crashes the app.
class FixtureDraftStore {
  FixtureDraftStore(this._store);

  final KeyValueStore _store;

  static String key(String tournamentId) => 'fixture.v1.draft.$tournamentId';

  Future<FixtureDraft?> load(String tournamentId) async {
    final text = await _store.read(key(tournamentId));
    if (text == null || text.isEmpty) return null;
    try {
      return FixtureDraft.tryFromJson(jsonDecode(text));
    } on FormatException {
      return null;
    }
  }

  Future<void> save(FixtureDraft draft) =>
      _store.write(key(draft.tournamentId), jsonEncode(draft.toJson()));

  Future<void> clear(String tournamentId) => _store.remove(key(tournamentId));
}
