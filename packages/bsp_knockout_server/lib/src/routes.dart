import 'dart:async';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'auth_jwt.dart';
import 'events.dart';
import 'handlers.dart';
import 'repo_pg.dart';
import 'service.dart';

/// Resolves the actor of every request (public routes simply ignore it) and stores it in `request.context['actor']`.
Middleware attachActor(Authenticator authenticate) => (Handler inner) => (Request request) async {
      Object? actor;
      try {
        actor = await authenticate(request);
      } catch (_) {
        actor = null;
      }
      final ctx = <String, Object>{};
      if (actor != null) ctx['actor'] = actor;
      return inner(request.change(context: ctx));
    };

/// Router for `/api/tournaments/<tournamentId>/knockout/...` (change [basePath] to mount elsewhere).
Router createKnockoutRouter(KnockoutHandlers h, {String basePath = '/api/tournaments'}) {
  final k = '$basePath/<tournamentId>/knockout';
  final r = Router();
  // public, read-only
  r.get('$k/bracket', h.getBracket);
  r.get('$k/rounds/<roundNumber>', h.getRound);
  r.get('$k/progress', h.getProgress);
  r.get('$k/champion', h.getChampion);
  r.get('$k/history', h.getHistory);
  r.get('$k/events', h.events);
  // authenticated (and re-authorized in the service)
  r.post('$k/initialize', h.initialize);
  r.post('$k/matches/<matchId>/advance', h.advance);
  r.get('$k/conflicts', h.conflicts);
  r.post('$k/conflicts/<conflictId>/resolve', h.resolveConflict);
  return r;
}

/// Everything wired together.
class KnockoutModule {
  KnockoutModule({required this.repo, required this.service, required this.handlers, required this.handler, required this.listener});

  final PgKnockoutRepo repo;
  final KnockoutService service;
  final KnockoutHandlers handlers;

  /// Mount this in your shelf server.
  final Handler handler;
  final PgListener listener;
  KnockoutBus get bus => repo.bus;

  /// Call on shutdown.
  Future<void> stop() => listener.stop();
}

/// One-call wiring:
/// ```dart
/// final knockout = registerKnockout(repo: PgKnockoutRepo.connect(url), authenticate: jwtAuthenticator(secret));
/// // Step 1.9 hook (after Match Management saves a confirmed result and bumps result_version):
/// await knockout.service.reconcileMatch(tournamentId: tid, matchId: mid, actor: actor);
/// ```
KnockoutModule registerKnockout({
  required PgKnockoutRepo repo,
  required Authenticator authenticate,
  CanView? canView,
  String basePath = '/api/tournaments',
  Duration heartbeat = const Duration(seconds: 25),
  int maxStreams = 2000,
}) {
  final service = KnockoutService(repo: repo);
  final listener = repo.startListening();
  final handlers = KnockoutHandlers(service: service, bus: repo.bus, canView: canView, heartbeat: heartbeat, maxStreams: maxStreams);
  final router = createKnockoutRouter(handlers, basePath: basePath);
  final handler = const Pipeline().addMiddleware(attachActor(authenticate)).addHandler(router.call);
  return KnockoutModule(repo: repo, service: service, handlers: handlers, handler: handler, listener: listener);
}
