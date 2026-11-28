import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../storage/shared_preferences_provider.dart';

/// Small pictures (logos, player photos) kept on the phone as base64.
class TeamImageStore {
  TeamImageStore(this._prefs);

  final SharedPreferences _prefs;
  final Map<String, Uint8List?> _cache = {};

  static String _key(String key) => 'team_img_v1_$key';

  Uint8List? get(String key) {
    if (_cache.containsKey(key)) return _cache[key];
    Uint8List? bytes;
    try {
      final text = _prefs.getString(_key(key));
      if (text != null) bytes = base64Decode(text);
    } catch (_) {
      bytes = null;
    }
    _cache[key] = bytes;
    return bytes;
  }

  Future<void> put(String key, Uint8List bytes) async {
    _cache[key] = bytes;
    await _prefs.setString(_key(key), base64Encode(bytes));
  }

  Future<void> remove(String key) async {
    _cache[key] = null;
    await _prefs.remove(_key(key));
  }
}

final teamImageStoreProvider = Provider<TeamImageStore>(
  (ref) => TeamImageStore(ref.watch(sharedPreferencesProvider)),
);
