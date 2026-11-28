import 'package:flutter/material.dart';

import 'api.dart';
import 'common.dart';
import 'types.dart';

const Map<String, String> _kStatusLabel = <String, String>{
  'submitted': 'জমা হয়েছে',
  'under_review': 'পর্যালোচনা চলছে',
  'decision_made': 'সিদ্ধান্ত হয়েছে',
};

/// The logged-in user's own reports and their (neutral) status.
/// Set [embedded] to true to get just the body (no Scaffold/AppBar).
class MyReportsPage extends StatefulWidget {
  const MyReportsPage({super.key, this.api, this.embedded = false});

  final SafetyApi? api;
  final bool embedded;

  @override
  State<MyReportsPage> createState() => _MyReportsPageState();
}

class _MyReportsPageState extends State<MyReportsPage> {
  late final SafetyApi _api = widget.api ?? safetyApi;
  List<MyReportItem>? _items;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _items = null;
      _error = '';
    });
    try {
      final r = await _api.myReports(limit: 50, offset: 0);
      if (!mounted) return;
      setState(() => _items = r.items);
    } on SafetyError catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  Widget _body() {
    if (_error.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: SafetyErrorBanner(key: const Key('error-banner'), message: _error, onRetry: _load),
      );
    }
    final items = _items;
    if (items == null) {
      return const Padding(padding: EdgeInsets.all(16), child: SafetySkeleton(height: 128));
    }
    if (items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(
          child: Text(
            'আপনি এখনো কোনো রিপোর্ট করেননি।',
            style: TextStyle(color: SafetyColors.grey),
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final r = items[i];
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SelectableText(
                r.referenceId,
                style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w600, fontSize: 14),
              ),
              Text(
                '${r.targetType} · ${r.categoryKey} · ${fmtDateShort(r.createdAt)}',
                style: const TextStyle(fontSize: 14, color: SafetyColors.grey),
              ),
              const SizedBox(height: 4),
              SafetyPill(_kStatusLabel[r.status] ?? r.status),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) return _body();
    return Scaffold(appBar: AppBar(title: const Text('আমার রিপোর্ট')), body: _body());
  }
}
