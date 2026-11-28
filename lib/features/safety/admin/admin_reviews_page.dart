import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../common.dart';
import '../star_rating.dart';
import '../types.dart';

const int _kPageSize = 20;

final RegExp _uuidLike = RegExp(r'^[0-9a-f-]{36}$', caseSensitive: false);

enum _Phase { loading, ready, error }

/// Review moderation (hide / restore). Set [embedded] to true to get just the body.
class AdminReviewsPage extends StatefulWidget {
  const AdminReviewsPage({super.key, this.api, this.embedded = false});

  final SafetyApi? api;
  final bool embedded;

  @override
  State<AdminReviewsPage> createState() => _AdminReviewsPageState();
}

class _AdminReviewsPageState extends State<AdminReviewsPage> {
  late final SafetyApi _api = widget.api ?? safetyApi;
  final TextEditingController _reason = TextEditingController();

  List<AdminReviewRow> _rows = <AdminReviewRow>[];
  int _total = 0;
  int _page = 0;
  String _status = '';
  bool _reportedOnly = false;
  String _rating = '';
  String _tournament = '';
  _Phase _phase = _Phase.loading;
  String _error = '';
  String? _hiding;
  String _cat = 'spam';
  bool _busy = false;
  int _seq = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final int seq = ++_seq;
    setState(() => _phase = _Phase.loading);
    try {
      final String t = _tournament.trim();
      final Paged<AdminReviewRow> l = await _api.admin.listReviews(<String, dynamic>{
        'p_status': _status.isEmpty ? null : _status,
        'p_rating': _rating.isEmpty ? null : int.parse(_rating),
        'p_tournament': _uuidLike.hasMatch(t) ? t : null,
        'p_reported_only': _reportedOnly,
        'p_limit': _kPageSize,
        'p_offset': _page * _kPageSize,
      });
      if (!mounted || seq != _seq) return;
      setState(() {
        _rows = l.items;
        _total = l.total;
        _error = '';
        _phase = _Phase.ready;
      });
    } on SafetyError catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _error = e.message;
        _phase = _Phase.error;
      });
    }
  }

  void _filter(VoidCallback change) {
    setState(() {
      change();
      _page = 0;
    });
    _load();
  }

  Future<void> _run(Future<void> Function() fn) async {
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await fn();
      if (!mounted) return;
      setState(() => _hiding = null);
      _reason.clear();
      await _load();
    } on SafetyError catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore(AdminReviewRow r) async {
    final bool ok = await confirmDialog(context, 'রিভিউটি আবার দৃশ্যমান করবেন?');
    if (!ok || !mounted) return;
    await _run(() => _api.admin.restoreReview(r.id, 'Restored by admin after review'));
  }

  @override
  Widget build(BuildContext context) {
    final Widget body = ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        _filters(),
        const SizedBox(height: 16),
        if (_error.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SafetyErrorBanner(
              key: const Key('error-banner'),
              message: _error,
              onRetry: _phase == _Phase.error ? _load : null,
            ),
          ),
        if (_phase == _Phase.loading) const SafetySkeleton(height: 160),
        if (_phase == _Phase.ready && _rows.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: const Text(
              'কোনো রিভিউ নেই।',
              textAlign: TextAlign.center,
              style: TextStyle(color: SafetyColors.grey),
            ),
          ),
        if (_phase != _Phase.loading)
          for (final r in _rows) _rowTile(r),
        const SizedBox(height: 8),
        SafetyPager(
          page: _page,
          total: _total,
          pageSize: _kPageSize,
          onPrev: () {
            setState(() => _page -= 1);
            _load();
          },
          onNext: () {
            setState(() => _page += 1);
            _load();
          },
        ),
      ],
    );
    if (widget.embedded) return body;
    return Scaffold(appBar: AppBar(title: const Text('Review Moderation')), body: body);
  }

  Widget _filters() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        SizedBox(
          width: 150,
          child: SafetyDropdown(
            key: const Key('rv-status'),
            label: 'স্ট্যাটাস',
            allLabel: 'সব',
            value: _status,
            options: const <MapEntry<String, String>>[
              MapEntry<String, String>('visible', 'Visible'),
              MapEntry<String, String>('hidden', 'Hidden'),
            ],
            onChanged: (v) => _filter(() => _status = v),
          ),
        ),
        SizedBox(
          width: 150,
          child: SafetyDropdown(
            key: const Key('rv-rating'),
            label: 'রেটিং',
            allLabel: 'সব রেটিং',
            value: _rating,
            options: const <MapEntry<String, String>>[
              MapEntry<String, String>('5', '5 স্টার'),
              MapEntry<String, String>('4', '4 স্টার'),
              MapEntry<String, String>('3', '3 স্টার'),
              MapEntry<String, String>('2', '2 স্টার'),
              MapEntry<String, String>('1', '1 স্টার'),
            ],
            onChanged: (v) => _filter(() => _rating = v),
          ),
        ),
        SizedBox(
          width: 300,
          child: TextField(
            key: const Key('rv-tournament'),
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 400), () {
                if (!mounted) return;
                _filter(() => _tournament = v);
              });
            },
            decoration: const InputDecoration(
              labelText: 'Tournament ID',
              hintText: 'Tournament ID',
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Checkbox(
              key: const Key('rv-reported-only'),
              value: _reportedOnly,
              onChanged: (v) => _filter(() => _reportedOnly = v ?? false),
            ),
            const Text('শুধু রিপোর্টকৃত', style: TextStyle(fontSize: 14)),
          ],
        ),
      ],
    );
  }

  Widget _rowTile(AdminReviewRow r) {
    final bool hidden = r.status == 'hidden';
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              StarRating(value: r.rating, size: StarSize.sm),
              SafetyPill(
                r.status,
                background: hidden ? SafetyColors.grey200 : SafetyColors.emerald100,
                foreground: hidden ? SafetyColors.grey800 : SafetyColors.emerald700,
              ),
              if (r.reportCount > 0)
                SafetyPill(
                  '${r.reportCount} রিপোর্ট',
                  background: SafetyColors.amber100,
                  foreground: SafetyColors.amber800,
                ),
            ],
          ),
          const SizedBox(height: 4),
          SelectableText(
            'Review ${r.id} · Tournament ${r.tournamentId} · User ${r.userId}',
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: SafetyColors.grey),
          ),
          if (r.title != null && r.title!.isNotEmpty)
            Text(r.title!, style: const TextStyle(fontWeight: FontWeight.w500)),
          Text(r.reviewText, style: const TextStyle(fontSize: 14)),
          if (_hiding == r.id)
            _hidePanel(r)
          else if (!hidden)
            TextButton(
              key: Key('hide-${r.id}'),
              style: TextButton.styleFrom(foregroundColor: SafetyColors.red),
              onPressed: () => setState(() {
                _hiding = r.id;
                _reason.clear();
              }),
              child: const Text('Hide'),
            )
          else
            TextButton(
              key: Key('restore-${r.id}'),
              style: TextButton.styleFrom(foregroundColor: SafetyColors.emerald),
              onPressed: _busy ? null : () => _restore(r),
              child: const Text('Restore'),
            ),
        ],
      ),
    );
  }

  Widget _hidePanel(AdminReviewRow r) {
    final bool reasonOk = _reason.text.trim().length >= 10;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: const Color(0x14808080), borderRadius: BorderRadius.circular(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'মনে রাখুন: শুধু নেগেটিভ রেটিং বা নেগেটিভ মতামতের কারণে রিভিউ হাইড করা যাবে না।',
            style: TextStyle(fontSize: 12, color: SafetyColors.amber800),
          ),
          const SizedBox(height: 8),
          SafetyDropdown(
            key: const Key('hide-category'),
            label: 'কারণের ধরন',
            value: _cat,
            includeAll: false,
            options: <MapEntry<String, String>>[
              for (final h in hideReasons) MapEntry<String, String>(h[0], h[1]),
            ],
            onChanged: (v) => setState(() => _cat = v),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('hide-reason'),
            controller: _reason,
            minLines: 2,
            maxLines: 4,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'কারণ',
              hintText: 'কারণ (কমপক্ষে ১০ অক্ষর)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  key: const Key('hide-cancel'),
                  onPressed: () => setState(() => _hiding = null),
                  child: const Text('বাতিল'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  key: const Key('hide-confirm'),
                  style: FilledButton.styleFrom(backgroundColor: SafetyColors.red),
                  onPressed: (_busy || !reasonOk)
                      ? null
                      : () => _run(() => _api.admin.hideReview(r.id, _cat, _reason.text)),
                  child: const Text('Hide নিশ্চিত করুন'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
