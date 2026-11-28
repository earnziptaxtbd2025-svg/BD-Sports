/// A data-free "something changed" signal.
class BusEvent {
  BusEvent(this.tournamentId, this.at);

  final String tournamentId;
  final String at;
}

typedef BusListener = void Function(BusEvent event);
typedef Unsubscribe = void Function();

/// Tiny in-process pub/sub used for live (Server-Sent Events) updates. Payloads carry no tournament data,
/// only "something changed" - clients then re-fetch through the normal, permission-checked API.
class KnockoutBus {
  final Map<String, Set<BusListener>> _subs = {};

  Unsubscribe subscribe(String tournamentId, BusListener fn) {
    final k = tournamentId.toString();
    _subs.putIfAbsent(k, () => <BusListener>{}).add(fn);
    return () {
      final set = _subs[k];
      set?.remove(fn);
      if (set != null && set.isEmpty) _subs.remove(k);
    };
  }

  void publish(String tournamentId) {
    final listeners = List<BusListener>.of(_subs[tournamentId.toString()] ?? const <BusListener>{});
    final event = BusEvent(tournamentId, DateTime.now().toUtc().toIso8601String());
    for (final fn in listeners) {
      try {
        fn(event);
      } catch (_) {
        // a dead socket must not break the others
      }
    }
  }

  int count(String tournamentId) => _subs[tournamentId.toString()]?.length ?? 0;
}
