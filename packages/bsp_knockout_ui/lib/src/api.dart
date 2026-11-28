import 'dart:async';
import 'dart:convert';

import 'package:bsp_knockout_core/bsp_knockout_core.dart';
import 'package:http/http.dart' as http;

/// Error returned by the knockout API (or a network problem).
class KnockoutApiException implements Exception {
  KnockoutApiException(this.message, {this.code, this.details, this.statusCode});

  final String message;
  final String? code;
  final Object? details;
  final int? statusCode;

  /// Matches listed by a `DOWNSTREAM_LOCKED` error.
  List<AffectedMatch> get affected {
    final d = details;
    if (d is! Map || d['affected'] is! List) return const [];
    return (d['affected'] as List).map((e) => AffectedMatch.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  @override
  String toString() => message;
}

/// One Server-Sent Event.
class SseMessage {
  const SseMessage(this.event, this.data);

  final String event;
  final String data;
}

/// Parses a `text/event-stream` byte stream into events.
Stream<SseMessage> parseSse(Stream<List<int>> bytes) async* {
  var event = 'message';
  final data = <String>[];
  await for (final line in bytes.transform(utf8.decoder).transform(const LineSplitter())) {
    if (line.isEmpty) {
      if (data.isNotEmpty || event != 'message') yield SseMessage(event, data.join('\n'));
      event = 'message';
      data.clear();
      continue;
    }
    if (line.startsWith(':')) continue; // comment / keep-alive
    final i = line.indexOf(':');
    final field = i < 0 ? line : line.substring(0, i);
    var value = i < 0 ? '' : line.substring(i + 1);
    if (value.startsWith(' ')) value = value.substring(1);
    if (field == 'event') {
      event = value;
    } else if (field == 'data') {
      data.add(value);
    }
  }
}

/// HTTP client for `/api/tournaments/:id/knockout/...`. The UI never decides a winner: it renders what the
/// backend returns and asks the backend to reconcile.
class KnockoutApi {
  KnockoutApi({
    required this.baseUrl,
    this.getToken,
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
    this.reconnectDelay = const Duration(seconds: 3),
  }) : _client = client ?? http.Client();

  /// e.g. `https://api.example.com/api`
  final String baseUrl;

  /// Returns the signed-in user's access token (or null). Replace with your app's session accessor.
  final FutureOr<String?> Function()? getToken;
  final Duration timeout;
  final Duration reconnectDelay;
  final http.Client _client;

  Uri _uri(String tournamentId, String path, [Map<String, String>? query]) {
    final base = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    return Uri.parse('$base/tournaments/${Uri.encodeComponent(tournamentId)}/knockout$path').replace(queryParameters: query);
  }

  Future<Map<String, String>> _headers({bool json = false, bool sse = false}) async {
    final headers = <String, String>{'Accept': sse ? 'text/event-stream' : 'application/json'};
    final token = await getToken?.call();
    if (token != null && token.isNotEmpty) headers['Authorization'] = 'Bearer $token';
    if (json) headers['Content-Type'] = 'application/json';
    return headers;
  }

  Future<Json> _call(String method, Uri uri, {Object? body}) async {
    final headers = await _headers(json: body != null);
    final http.Response res;
    try {
      res = method == 'GET'
          ? await _client.get(uri, headers: headers).timeout(timeout)
          : await _client.post(uri, headers: headers, body: body == null ? null : jsonEncode(body)).timeout(timeout);
    } on TimeoutException {
      throw KnockoutApiException('The request timed out. Check your connection and try again.');
    } catch (_) {
      throw KnockoutApiException('Network error. Check your connection and try again.');
    }
    Json? out;
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is Map) out = Map<String, dynamic>.from(decoded);
    } catch (_) {
      // non-JSON error page
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final err = out?['error'];
      final map = err is Map ? err : const <String, dynamic>{};
      throw KnockoutApiException(
        (map['message'] as String?) ?? 'Request failed (${res.statusCode}).',
        code: map['code'] as String?,
        details: map['details'],
        statusCode: res.statusCode,
      );
    }
    return out ?? <String, dynamic>{};
  }

  Future<BracketDto> bracket(String tournamentId) async => BracketDto.fromJson(await _call('GET', _uri(tournamentId, '/bracket')));

  Future<List<ConflictDto>> conflicts(String tournamentId) async {
    final out = await _call('GET', _uri(tournamentId, '/conflicts'));
    return (out['conflicts'] as List? ?? const []).map((e) => ConflictDto.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<HistoryPageDto> history(String tournamentId, {int limit = 30, int? before}) async =>
      HistoryPageDto.fromJson(await _call('GET', _uri(tournamentId, '/history', {'limit': '$limit', if (before != null) 'before': '$before'})));

  Future<void> advance(String tournamentId, String matchId) async {
    await _call('POST', _uri(tournamentId, '/matches/${Uri.encodeComponent(matchId)}/advance'));
  }

  Future<void> initialize(String tournamentId, {bool thirdPlace = false}) async {
    await _call('POST', _uri(tournamentId, '/initialize'), body: {'thirdPlace': thirdPlace});
  }

  Future<void> resolveConflict(String tournamentId, String conflictId, String resolution) async {
    await _call('POST', _uri(tournamentId, '/conflicts/${Uri.encodeComponent(conflictId)}/resolve'), body: {'resolution': resolution});
  }

  /// Live "something changed" signals. Reconnects automatically; emits an `error` message when the connection drops.
  Stream<SseMessage> events(String tournamentId) async* {
    while (true) {
      try {
        final request = http.Request('GET', _uri(tournamentId, '/events'));
        request.headers.addAll(await _headers(sse: true));
        final res = await _client.send(request);
        if (res.statusCode != 200) throw KnockoutApiException('Live updates unavailable (${res.statusCode}).', statusCode: res.statusCode);
        await for (final msg in parseSse(res.stream)) {
          yield msg;
        }
      } catch (_) {
        // fall through to the error signal below
      }
      yield const SseMessage('error', '');
      await Future<void>.delayed(reconnectDelay);
    }
  }

  void close() => _client.close();
}
