import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

/// Error with a user-presentable message (from the server's `{ok:false,error:{message}}`).
class ApiException implements Exception {
  final String message;
  final int? status;
  final String? code;
  ApiException(this.message, {this.status, this.code});
  @override
  String toString() => message;
}

/// Everything the Notification Center needs from the backend (fake it in tests).
abstract class NotificationsApi {
  /// [filter]: all | unread | tournaments | registration | matches. [type]: optional exact category.
  Future<NotificationPage> list({int limit = 20, int? cursor, String filter = 'all', String? type});
  Future<int> unreadCount();
  Future<int> markRead(int id);
  Future<int> markUnread(int id);
  Future<int> markAllRead();
  Future<int> delete(int id);
  Future<Map<String, bool>> getPreferences();
  Future<Map<String, bool>> updatePreferences(Map<String, bool> changes);

  /// Push: register this device's FCM/APNs token (the provider itself is server-side, see README).
  Future<void> registerDevice(String token, String platform);
  Future<void> unregisterDevice(String token);
}

class HttpNotificationsApi implements NotificationsApi {
  final String baseUrl;
  final String token;
  final http.Client _client;

  HttpNotificationsApi({required this.baseUrl, required this.token, http.Client? client})
      : _client = client ?? http.Client();

  Uri _uri(String path, [Map<String, String>? q]) {
    final base = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    return Uri.parse('$base/api$path').replace(queryParameters: (q == null || q.isEmpty) ? null : q);
  }

  Future<dynamic> _call(String method, String path, {Map<String, String>? query, Object? body}) async {
    if (token.isEmpty) {
      throw ApiException('Please sign in to continue.');
    }
    final req = http.Request(method, _uri(path, query))
      ..headers['Authorization'] = 'Bearer $token'
      ..headers['Content-Type'] = 'application/json';
    if (body != null) req.body = jsonEncode(body);
    final http.Response res;
    try {
      res = await http.Response.fromStream(await _client.send(req).timeout(const Duration(seconds: 20)));
    } on Exception {
      throw ApiException('Network problem. Please try again.');
    }
    Map<String, dynamic>? j;
    try {
      j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      j = null;
    }
    if (res.statusCode < 200 || res.statusCode >= 300 || j == null || j['ok'] != true) {
      final err = j?['error'] as Map<String, dynamic>?;
      throw ApiException((err?['message'] as String?) ?? 'Network problem. Please try again.',
          status: res.statusCode, code: err?['code'] as String?);
    }
    return j['data'];
  }

  Map<String, bool> _prefs(dynamic d) => {
        for (final s in prefSettings) s.key: (d as Map)[s.key] as bool,
      };

  @override
  Future<NotificationPage> list({int limit = 20, int? cursor, String filter = 'all', String? type}) async {
    final q = <String, String>{'limit': '$limit'};
    if (filter == 'unread') {
      q['unread'] = '1';
    } else if (filter != 'all') {
      q['group'] = filter;
    }
    if (type != null) q['type'] = type;
    if (cursor != null) q['cursor'] = '$cursor';
    final d = await _call('GET', '/notifications', query: q) as Map<String, dynamic>;
    return NotificationPage(
      [for (final i in d['items'] as List) AppNotification.fromJson(i as Map<String, dynamic>)],
      d['next_cursor'] as int?,
      d['unread_count'] as int,
    );
  }

  @override
  Future<int> unreadCount() async =>
      (await _call('GET', '/notifications/unread-count') as Map)['unread_count'] as int;

  @override
  Future<int> markRead(int id) async => (await _call('PATCH', '/notifications/$id/read') as Map)['unread_count'] as int;

  @override
  Future<int> markUnread(int id) async =>
      (await _call('PATCH', '/notifications/$id/unread') as Map)['unread_count'] as int;

  @override
  Future<int> markAllRead() async => (await _call('PATCH', '/notifications/read-all') as Map)['unread_count'] as int;

  @override
  Future<int> delete(int id) async => (await _call('DELETE', '/notifications/$id') as Map)['unread_count'] as int;

  @override
  Future<Map<String, bool>> getPreferences() async => _prefs(await _call('GET', '/notifications/preferences'));

  @override
  Future<Map<String, bool>> updatePreferences(Map<String, bool> changes) async =>
      _prefs(await _call('PUT', '/notifications/preferences', body: changes));

  @override
  Future<void> registerDevice(String token, String platform) async {
    await _call('POST', '/notifications/devices', body: {'device_token': token, 'platform': platform});
  }

  @override
  Future<void> unregisterDevice(String token) async {
    await _call('DELETE', '/notifications/devices/${Uri.encodeComponent(token)}');
  }

  // ---- organizer/admin actions (the only way notification events arise) ----
  Future<Map<String, dynamic>> changeTournamentStatus(int tournamentId, String status) async =>
      Map<String, dynamic>.from(
          await _call('PATCH', '/tournaments/$tournamentId/status', body: {'status': status}) as Map);

  /// [scheduledAtIso] must carry a UTC offset, e.g. 2026-12-01T10:00:00Z.
  Future<Map<String, dynamic>> setMatchSchedule(int matchId, String scheduledAtIso) async =>
      Map<String, dynamic>.from(
          await _call('PATCH', '/matches/$matchId/schedule', body: {'scheduled_at': scheduledAtIso}) as Map);
}
