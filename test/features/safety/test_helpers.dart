import 'dart:async';

import 'package:flutter/material.dart';

class RpcCall {
  RpcCall(this.fn, this.args);

  final String fn;
  final Map<String, dynamic> args;
}

typedef RpcHandler = FutureOr<dynamic> Function(Map<String, dynamic> args);

/// A fake for `SafetyApi(rpc: fake.call)`: records every call and answers
/// from [handlers] (keyed by the SQL function name).
class FakeRpc {
  FakeRpc(this.handlers);

  final Map<String, RpcHandler> handlers;
  final List<RpcCall> calls = <RpcCall>[];

  Future<dynamic> call(String fn, Map<String, dynamic> args) async {
    calls.add(RpcCall(fn, args));
    final h = handlers[fn];
    if (h == null) throw StateError('no handler for $fn');
    return await h(args);
  }

  Iterable<RpcCall> callsTo(String fn) => calls.where((c) => c.fn == fn);
}

Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

Map<String, dynamic> emptySummaryJson() => <String, dynamic>{
      'total': 0,
      'pending': 0,
      'under_review': 0,
      'approved': 0,
      'rejected': 0,
      'resolved': 0,
      'high_priority_open': 0,
      'needs_attention_targets': 0,
      'oldest_pending_at': null,
      'avg_resolution_hours': null,
      'by_category': <dynamic>[],
    };
