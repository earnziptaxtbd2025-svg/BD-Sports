import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:sqlite3/sqlite3.dart';

import 'errors.dart';

class Actor {
  const Actor({required this.id, required this.name, required this.role});

  final int id;
  final String name;

  /// 'admin' | 'organizer' | 'user'
  final String role;
}

/// A user just created by [createUser]; [token] is shown once, only its hash is stored.
class NewUser {
  const NewUser(
      {required this.id,
      required this.name,
      required this.role,
      required this.token});

  final int id;
  final String name;
  final String role;
  final String token;
}

String _hashToken(String token) => sha256.convert(utf8.encode(token)).toString();

final Random _secureRandom = Random.secure();

/// Create a user and return the raw API token (shown once, only its hash is stored).
NewUser createUser(Database db, {required String name, required String role}) {
  final bytes = List<int>.generate(24, (_) => _secureRandom.nextInt(256));
  // base64url without padding (24 bytes -> 32 chars, so there is no padding anyway)
  final token = base64Url.encode(bytes).replaceAll('=', '');
  db.execute('INSERT INTO users (name, role, token_hash) VALUES (?, ?, ?)',
      [name, role, _hashToken(token)]);
  return NewUser(id: db.lastInsertRowId, name: name, role: role, token: token);
}

final RegExp _bearer = RegExp(r'^Bearer\s+([A-Za-z0-9_-]{16,128})$');

bool _constantTimeEquals(String a, String b) {
  final x = utf8.encode(a);
  final y = utf8.encode(b);
  if (x.length != y.length) return false;
  var diff = 0;
  for (var i = 0; i < x.length; i++) {
    diff |= x[i] ^ y[i];
  }
  return diff == 0;
}

/// Resolve the actor from an Authorization header. Returns null for anonymous requests.
Actor? authenticate(Database db, String? authorizationHeader) {
  final match = _bearer.firstMatch(authorizationHeader ?? '');
  if (match == null) return null;
  final hash = _hashToken(match.group(1)!);
  final rows = db.select(
      'SELECT id, name, role, token_hash FROM users WHERE token_hash = ?', [hash]);
  if (rows.isEmpty) return null;
  final row = rows.first;
  // Defence in depth: constant-time confirmation of the hash.
  if (!_constantTimeEquals(row['token_hash'] as String, hash)) return null;
  return Actor(
      id: row['id'] as int,
      name: row['name'] as String,
      role: row['role'] as String);
}

/// Only organizers and admins may ever write results. Ordinary users are rejected outright.
void assertCanWriteResults(Actor? actor) {
  if (actor == null) throw Errors.unauthenticated();
  if (actor.role != 'admin' && actor.role != 'organizer') throw Errors.forbidden();
}

/// Admins manage any tournament; organizers only the ones they own.
/// [tournament] is a `tournaments` row (only `organizer_id` is read).
void assertCanManageTournament(Actor? actor, Map<String, Object?> tournament) {
  assertCanWriteResults(actor);
  if (actor!.role == 'admin') return;
  if (tournament['organizer_id'] != actor.id) throw Errors.forbidden();
}

void assertAdmin(Actor? actor) {
  if (actor == null) throw Errors.unauthenticated();
  if (actor.role != 'admin') throw Errors.forbidden();
}
