import 'dart:async';

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:shelf/shelf.dart';

import 'models.dart';

/// Resolves the signed-in user of a request (or `null`). Replace it with your own session accessor if needed.
typedef Authenticator = FutureOr<Actor?> Function(Request request);

/// Authenticator that never signs anyone in (public read-only API).
Future<Actor?> anonymousAuthenticator(Request request) async => null;

/// Verifies a Supabase-style HS256 access token (`Authorization: Bearer <jwt>`).
/// User id = `sub`; role = `app_metadata.role` (falls back to `user`).
/// ADAPT this to how your app stores roles: the engine only needs `Actor(id, role)`.
Authenticator jwtAuthenticator(String secret) {
  final key = SecretKey(secret);
  return (Request request) {
    final header = request.headers['authorization'];
    if (header == null || !header.toLowerCase().startsWith('bearer ')) return null;
    try {
      final jwt = JWT.verify(header.substring(7).trim(), key);
      final payload = jwt.payload;
      if (payload is! Map) return null;
      final sub = payload['sub'];
      if (sub == null) return null;
      final meta = payload['app_metadata'];
      final role = meta is Map && meta['role'] is String ? meta['role'] as String : 'user';
      return Actor(id: sub.toString(), role: role);
    } catch (_) {
      return null; // expired / invalid token -> treated as signed out; the service answers 401
    }
  };
}
