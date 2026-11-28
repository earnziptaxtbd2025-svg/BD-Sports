import 'dart:convert';

import '../domain/json_read.dart';
import 'fixture_ports.dart';

enum OutboxKind { confirm, replace }

enum OutboxState { pending, failed }

/// A fixture write waiting for the server. [id] doubles as the idempotency key.
class OutboxOperation {
  const OutboxOperation({
    required this.id,
    required this.tournamentId,
    required this.kind,
    required this.payload,
    required this.createdAt,
    this.state = OutboxState.pending,
    this.errorCode,
    this.attempts = 0,
  });

  final String id;
  final String tournamentId;
  final OutboxKind kind;
  final Map<String, Object?> payload;
  final DateTime createdAt;
  final OutboxState state;
  final String? errorCode;
  final int attempts;

  OutboxOperation copyWith({
    OutboxState? state,
    String? errorCode,
    bool clearError = false,
    int? attempts,
  }) {
    return OutboxOperation(
      id: id,
      tournamentId: tournamentId,
      kind: kind,
      payload: payload,
      createdAt: createdAt,
      state: state ?? this.state,
      errorCode: clearError ? null : (errorCode ?? this.errorCode),
      attempts: attempts ?? this.attempts,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'tournamentId': tournamentId,
        'kind': kind.name,
        'payload': payload,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'state': state.name,
        'errorCode': errorCode,
        'attempts': attempts,
      };

  factory OutboxOperation.fromJson(Object? raw) {
    final json = JsonRead.map(raw, 'outbox operation');
    final kind = OutboxKind.values.where((k) => k.name == json['kind']);
    final state = OutboxState.values.where((s) => s.name == json['state']);
    if (kind.isEmpty) throw FixtureParseException('unknown outbox kind');
    return OutboxOperation(
      id: JsonRead.string(json, 'id'),
      tournamentId: JsonRead.string(json, 'tournamentId'),
      kind: kind.first,
      payload: JsonRead.map(json['payload'], 'payload'),
      createdAt: JsonRead.dateTime(json, 'createdAt'),
      state: state.isEmpty ? OutboxState.pending : state.first,
      errorCode: JsonRead.stringOrNull(json, 'errorCode'),
      attempts: JsonRead.integerOrNull(json, 'attempts') ?? 0,
    );
  }
}

/// Outbox port. To reuse the app's existing outbox, implement this interface
/// on top of it; [StoreFixtureOutbox] is a standalone default.
abstract interface class FixtureOutbox {
  /// Idempotent: enqueueing an operation id that already exists does nothing.
  Future<void> enqueue(OutboxOperation operation);

  /// Oldest first.
  Future<List<OutboxOperation>> all();
  Future<void> update(OutboxOperation operation);
  Future<void> remove(String operationId);
}

class StoreFixtureOutbox implements FixtureOutbox {
  StoreFixtureOutbox(this._store);

  static const String _key = 'fixture.v1.outbox';
  final KeyValueStore _store;

  @override
  Future<List<OutboxOperation>> all() async {
    final text = await _store.read(_key);
    if (text == null || text.isEmpty) return <OutboxOperation>[];
    try {
      final decoded = jsonDecode(text);
      if (decoded is! List) return <OutboxOperation>[];
      final list = <OutboxOperation>[];
      for (final item in decoded) {
        final op = JsonRead.guard(() => OutboxOperation.fromJson(item));
        if (op != null) list.add(op);
      }
      list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return list;
    } on FormatException {
      return <OutboxOperation>[];
    }
  }

  Future<void> _save(List<OutboxOperation> list) =>
      _store.write(_key, jsonEncode(list.map((o) => o.toJson()).toList()));

  @override
  Future<void> enqueue(OutboxOperation operation) async {
    final list = await all();
    if (list.any((o) => o.id == operation.id)) return;
    await _save(<OutboxOperation>[...list, operation]);
  }

  @override
  Future<void> update(OutboxOperation operation) async {
    final list = await all();
    await _save(<OutboxOperation>[
      for (final o in list) o.id == operation.id ? operation : o,
    ]);
  }

  @override
  Future<void> remove(String operationId) async {
    final list = await all();
    await _save(<OutboxOperation>[
      for (final o in list)
        if (o.id != operationId) o,
    ]);
  }
}
