import 'dart:async';
import 'dart:convert';

import 'package:bsp_knockout_core/bsp_knockout_core.dart';
import 'package:flutter/foundation.dart';

import 'api.dart';

/// Message banner (success or error, optionally listing affected matches).
class KbNotice {
  const KbNotice.ok(this.text)
      : isError = false,
        affected = const [];
  const KbNotice.err(this.text, [this.affected = const []]) : isError = true;

  final String text;
  final bool isError;
  final List<AffectedMatch> affected;
}

/// State + behaviour of the bracket screen: loading, live updates (SSE) with polling fallback, organizer actions,
/// history. The UI never decides a winner - it renders what the backend returns and asks the backend to reconcile.
class KnockoutController extends ChangeNotifier {
  KnockoutController({
    required this.api,
    required this.tournamentId,
    this.organizer = false,
    this.pollInterval = const Duration(seconds: 10),
    this.live = true,
    this.liveDebounce = const Duration(milliseconds: 150),
  });

  final KnockoutApi api;
  final String tournamentId;
  final bool organizer;
  final Duration pollInterval;
  final bool live;
  final Duration liveDebounce;

  BracketDto? data;
  String? errorMessage;
  List<ConflictDto> conflicts = const [];
  KbNotice? notice;
  String? busy;
  bool liveOn = false;
  HistoryPageDto? history;
  bool historyOpen = false;
  bool thirdOpt = false;

  bool _disposed = false;
  bool _foreground = true;
  Timer? _timer;
  Timer? _debounce;
  StreamSubscription<SseMessage>? _sse;
  String _sig = '';

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Initial load, live connection and polling fallback.
  Future<void> start() async {
    _connectLive();
    _schedule();
    await load();
  }

  Future<void> load() async {
    if (_disposed) return;
    try {
      final next = await api.bracket(tournamentId);
      var open = const <ConflictDto>[];
      if (organizer) {
        try {
          open = (await api.conflicts(tournamentId)).where((c) => c.isOpen).toList();
        } catch (_) {
          open = const [];
        }
      }
      final hadError = errorMessage != null;
      errorMessage = null;
      final sig = jsonEncode([next.toJson(), open.map((c) => c.toJson()).toList()]);
      if (sig == _sig && data != null && !hadError) return; // unchanged: skip the rebuild (but always redraw to clear an error banner)
      _sig = sig;
      data = next;
      conflicts = open;
    } catch (e) {
      errorMessage = e is KnockoutApiException ? e.message : '$e';
    }
    _notify();
  }

  Future<void> loadHistory({bool more = false}) async {
    if (_disposed) return;
    try {
      final out = await api.history(tournamentId, limit: 30, before: more ? history?.nextBefore : null);
      final current = history;
      history = more && current != null
          ? HistoryPageDto(entries: [...current.entries, ...out.entries], nextBefore: out.nextBefore)
          : out;
    } catch (_) {
      history ??= const HistoryPageDto(entries: [], failed: true);
    }
    _notify();
  }

  void setHistoryOpen(bool open) {
    historyOpen = open;
    if (open && history == null) unawaited(loadHistory());
    _notify();
  }

  void setThirdOpt(bool value) {
    thirdOpt = value;
    _notify();
  }

  Future<void> _act(String key, Future<void> Function() fn, String okText) async {
    busy = key;
    notice = null;
    _notify();
    try {
      await fn();
      notice = KbNotice.ok(okText);
    } on KnockoutApiException catch (e) {
      notice = KbNotice.err(e.message, e.affected);
    } catch (e) {
      notice = KbNotice.err('$e');
    }
    busy = null;
    _sig = '';
    await load();
    if (historyOpen) unawaited(loadHistory());
  }

  Future<void> advance(MatchDto m) => _act('m${m.id}', () => api.advance(tournamentId, m.id), 'Match ${m.matchNumber} winner advanced.');

  Future<void> initialize() => _act('init', () => api.initialize(tournamentId, thirdPlace: thirdOpt), 'Bracket is ready.');

  /// [resolution] is `retry` or `reset_downstream` (the UI asks for confirmation before the latter).
  Future<void> resolve(ConflictDto c, String resolution) => _act(
        'c${c.id}',
        () => api.resolveConflict(tournamentId, c.id, resolution),
        resolution == 'retry' ? 'Retry finished.' : 'Affected matches were reset and the correction was applied.',
      );

  // ---------- live updates (SSE) with polling fallback ----------
  void _connectLive() {
    if (!live) return;
    _sse = api.events(tournamentId).listen(_onSse);
  }

  void _onSse(SseMessage m) {
    switch (m.event) {
      case 'ready':
        liveOn = true;
        _sig = '';
        unawaited(load());
        _notify();
      case 'change':
        _debounce?.cancel();
        _debounce = Timer(liveDebounce, () {
          _sig = '';
          unawaited(load());
          if (historyOpen) unawaited(loadHistory());
        });
      case 'error':
        if (liveOn) {
          liveOn = false;
          _sig = '';
          _notify();
        }
    }
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(liveOn ? const Duration(seconds: 60) : pollInterval, () async {
      if (!_disposed && _foreground) await load();
      if (!_disposed) _schedule();
    });
  }

  /// Call with `false` while the app is in the background; going back to the foreground refreshes at once.
  void setForeground(bool value) {
    final resumed = value && !_foreground;
    _foreground = value;
    if (resumed) unawaited(load());
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _debounce?.cancel();
    unawaited(_sse?.cancel());
    super.dispose();
  }
}
