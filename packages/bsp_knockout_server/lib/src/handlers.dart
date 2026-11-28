import 'dart:async';
import 'dart:convert';

import 'package:bsp_knockout_core/bsp_knockout_core.dart';
import 'package:shelf/shelf.dart';

import 'events.dart';
import 'models.dart';
import 'service.dart';

/// Decides whether the (public) tournament may be seen by this request. Use it to hide drafts.
typedef CanView = FutureOr<bool> Function(Request request, String tournamentId);

final RegExp _idPattern = RegExp(r'^[0-9A-Za-z-]{1,64}$');

/// HTTP handlers (shelf). Path parameters are passed as plain arguments so tests can call them directly.
/// The signed-in user is read from `request.context['actor']` (set by [attachActor] in routes.dart).
class KnockoutHandlers {
  KnockoutHandlers({
    required this.service,
    this.bus,
    this.canView,
    this.heartbeat = const Duration(seconds: 25),
    this.maxStreams = 2000,
    void Function(Object error, StackTrace stack)? onError,
  }) : _onError = onError ?? _defaultOnError;

  final KnockoutService service;
  final KnockoutBus? bus;
  final CanView? canView;
  final Duration heartbeat;
  final int maxStreams;
  final void Function(Object error, StackTrace stack) _onError;
  int _streams = 0;

  /// Number of open live (SSE) connections.
  int get openStreams => _streams;

  static void _defaultOnError(Object error, StackTrace stack) => print('[knockout] $error\n$stack'); // internals stay in the server log

  static Actor? actorOf(Request r) => r.context['actor'] as Actor?;

  // ---------- helpers ----------
  KnockoutError _bad(String m) => KnockoutError('BAD_REQUEST', m, 400);

  String _id(String? v, String name) {
    if (v == null || !_idPattern.hasMatch(v)) throw _bad('Invalid $name.');
    return v;
  }

  int? _intParam(String? v, int? def, int min, int max) {
    if (v == null || v.isEmpty) return def;
    if (!RegExp(r'^\d{1,9}$').hasMatch(v)) throw _bad('Invalid number.');
    final n = int.parse(v);
    return n < min ? min : (n > max ? max : n);
  }

  Response _json(Object? body, [int status = 200]) =>
      Response(status, body: jsonEncode(body), headers: {'content-type': 'application/json; charset=utf-8'});

  Response _send(Object err, StackTrace stack) {
    if (err is KnockoutError) {
      return _json({
        'error': {'code': err.code, 'message': err.message, if (err.details != null) 'details': err.details},
      }, err.httpStatus);
    }
    _onError(err, stack);
    return _json({
      'error': {'code': 'INTERNAL', 'message': 'Something went wrong. Please try again.'},
    }, 500);
  }

  Future<Response> _wrap(Future<Response> Function() fn) async {
    try {
      return await fn();
    } catch (e, st) {
      return _send(e, st);
    }
  }

  Future<void> _visible(Request req, String tid) async {
    final cv = canView;
    if (cv != null && !(await cv(req, tid))) throw KnockoutError('NOT_FOUND', 'Tournament was not found.', 404);
  }

  Future<Response> _public(Request req, String tournamentId, FutureOr<Object?> Function(String tid) fn) => _wrap(() async {
        final t = _id(tournamentId, 'tournamentId');
        await _visible(req, t);
        return _json(await fn(t));
      });

  // ---------- public, read-only ----------
  Future<Response> getBracket(Request req, String tournamentId) => _public(req, tournamentId, (t) async => (await service.getBracket(t)).toJson());

  Future<Response> getRound(Request req, String tournamentId, String roundNumber) => _public(req, tournamentId, (t) async {
        if (!RegExp(r'^\d{1,2}$').hasMatch(roundNumber)) throw _bad('Invalid round.');
        return (await service.getRound(t, int.parse(roundNumber))).toJson();
      });

  Future<Response> getProgress(Request req, String tournamentId) => _public(req, tournamentId, (t) async => (await service.getProgress(t)).toJson());

  Future<Response> getChampion(Request req, String tournamentId) => _public(req, tournamentId, (t) async => (await service.getChampion(t)).toJson());

  Future<Response> getHistory(Request req, String tournamentId) => _public(req, tournamentId, (t) async {
        final q = req.url.queryParameters;
        final page = await service.getHistory(t, limit: _intParam(q['limit'], 100, 1, 200), before: _intParam(q['before'], null, 1, 2000000000));
        return page.toJson();
      });

  /// Server-Sent Events: a data-free "something changed" signal; clients re-fetch via the permission-checked API.
  Future<Response> events(Request req, String tournamentId) => _wrap(() async {
        final t = _id(tournamentId, 'tournamentId');
        await _visible(req, t);
        final b = bus;
        if (b == null) throw KnockoutError('LIVE_UNAVAILABLE', 'Live updates are not enabled.', 501);
        if (_streams >= maxStreams) throw KnockoutError('BUSY', 'Too many live connections. Poll instead.', 503);
        _streams++;

        late final StreamController<List<int>> ctrl;
        Timer? hb;
        Unsubscribe? unsub;
        var closed = false;
        void close() {
          if (closed) return;
          closed = true;
          hb?.cancel();
          unsub?.call();
          _streams--;
          if (!ctrl.isClosed) unawaited(ctrl.close());
        }

        void write(String s) {
          if (!ctrl.isClosed) ctrl.add(utf8.encode(s));
        }

        ctrl = StreamController<List<int>>(onCancel: close);
        write('retry: 3000\n\nevent: ready\ndata: {}\n\n');
        unsub = b.subscribe(t, (e) => write('event: change\ndata: ${jsonEncode({'at': e.at})}\n\n'));
        hb = Timer.periodic(heartbeat, (_) => write(': keep-alive\n\n'));
        return Response.ok(
          ctrl.stream,
          headers: {
            'content-type': 'text/event-stream',
            'cache-control': 'no-cache, no-transform',
            'connection': 'keep-alive',
            'x-accel-buffering': 'no',
          },
          context: {'shelf.io.buffer_output': false},
        );
      });

  // ---------- authenticated; authorization is enforced again inside the service ----------
  Future<Map<String, dynamic>> _body(Request req) async {
    try {
      final text = await req.readAsString();
      if (text.trim().isEmpty) return <String, dynamic>{};
      final decoded = jsonDecode(text);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : <String, dynamic>{};
    } on FormatException {
      throw _bad('Request body must be valid JSON.');
    }
  }

  Map<String, dynamic> _blockedBody(ReconcileResult r) => {
        'error': {
          'code': 'DOWNSTREAM_LOCKED',
          'message': r.reason,
          'details': {'affected': (r.affected ?? const <AffectedMatch>[]).map((a) => a.toJson()).toList(), 'conflictId': idOut(r.conflictId)},
        },
      };

  Future<Response> initialize(Request req, String tournamentId) => _wrap(() async {
        final tid = _id(tournamentId, 'tournamentId');
        final body = await _body(req);
        final res = await service.initializeBracket(tournamentId: tid, actor: actorOf(req), thirdPlace: body['thirdPlace'] == true);
        return _json(res.toJson());
      });

  Future<Response> advance(Request req, String tournamentId, String matchId) => _wrap(() async {
        // The body is ignored on purpose: the winner is read from the stored, confirmed match result.
        final result = await service.reconcileMatch(tournamentId: _id(tournamentId, 'tournamentId'), matchId: _id(matchId, 'matchId'), actor: actorOf(req));
        if (result.isBlocked) return _json(_blockedBody(result), 409);
        return _json({'result': result.toJson()});
      });

  Future<Response> conflicts(Request req, String tournamentId) => _wrap(() async {
        final list = await service.listConflicts(tournamentId: _id(tournamentId, 'tournamentId'), actor: actorOf(req));
        return _json({'conflicts': list.map((c) => c.toJson()).toList()});
      });

  Future<Response> resolveConflict(Request req, String tournamentId, String conflictId) => _wrap(() async {
        final tid = _id(tournamentId, 'tournamentId');
        final cid = _id(conflictId, 'conflictId');
        final body = await _body(req);
        final resolution = body['resolution'];
        final out = await service.resolveConflict(
          tournamentId: tid,
          conflictId: cid,
          resolution: resolution is String ? resolution : null,
          actor: actorOf(req),
        );
        if (out.outcome == 'blocked') return _json(_blockedBody(out.result), 409);
        return _json(out.toJson());
      });
}
