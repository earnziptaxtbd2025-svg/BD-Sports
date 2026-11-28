import 'package:flutter/material.dart';

import 'api.dart';
import 'common.dart';
import 'report_dialog.dart';
import 'star_rating.dart';
import 'types.dart';

const int _kPageSize = 10;

const List<MapEntry<ReviewSort, String>> _kSorts = <MapEntry<ReviewSort, String>>[
  MapEntry<ReviewSort, String>(ReviewSort.recent, 'সাম্প্রতিক'),
  MapEntry<ReviewSort, String>(ReviewSort.highest, 'সর্বোচ্চ রেটিং'),
  MapEntry<ReviewSort, String>(ReviewSort.lowest, 'সর্বনিম্ন রেটিং'),
];

enum _Phase { loading, ready, error }

/// Ratings + reviews block for the tournament details page.
/// Put it inside a scrollable (ListView / SingleChildScrollView).
class ReviewSection extends StatefulWidget {
  const ReviewSection({
    super.key,
    required this.tournamentId,
    required this.isLoggedIn,
    this.api,
  });

  final String tournamentId;
  final bool isLoggedIn;
  final SafetyApi? api;

  @override
  State<ReviewSection> createState() => _ReviewSectionState();
}

class _ReviewSectionState extends State<ReviewSection> {
  late final SafetyApi _api = widget.api ?? safetyApi;

  RatingSummary? _summary;
  List<ReviewItem> _items = <ReviewItem>[];
  int _total = 0;
  ReviewSort _sort = ReviewSort.recent;
  Eligibility? _elig;
  _Phase _phase = _Phase.loading;
  bool _loadingMore = false;
  String _error = '';
  bool _formOpen = false;
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    _loadFirst();
  }

  @override
  void didUpdateWidget(covariant ReviewSection old) {
    super.didUpdateWidget(old);
    if (old.tournamentId != widget.tournamentId || old.isLoggedIn != widget.isLoggedIn) {
      _loadFirst();
    }
  }

  Future<void> _loadFirst() async {
    final int seq = ++_seq;
    setState(() => _phase = _Phase.loading);
    try {
      final List<Object?> res = await Future.wait<Object?>(<Future<Object?>>[
        _api.ratingSummary(widget.tournamentId),
        _api.listReviews(widget.tournamentId, _sort, _kPageSize, 0),
        widget.isLoggedIn ? _api.eligibility(widget.tournamentId) : Future<Object?>.value(null),
      ]);
      if (!mounted || seq != _seq) return;
      final Paged<ReviewItem> l = res[1] as Paged<ReviewItem>;
      setState(() {
        _summary = res[0] as RatingSummary;
        _items = l.items;
        _total = l.total;
        _elig = res[2] as Eligibility?;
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

  Future<void> _loadMore() async {
    setState(() => _loadingMore = true);
    try {
      final Paged<ReviewItem> l =
          await _api.listReviews(widget.tournamentId, _sort, _kPageSize, _items.length);
      if (!mounted) return;
      setState(() {
        _items = <ReviewItem>[..._items, ...l.items];
        _total = l.total;
      });
    } on SafetyError catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _remove(String id) async {
    final bool ok = await confirmDialog(context, 'আপনার রিভিউটি মুছে ফেলতে চান?');
    if (!ok || !mounted) return;
    try {
      await _api.deleteReview(id);
      await _loadFirst();
    } on SafetyError catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text('রেটিং ও রিভিউ', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
        const SizedBox(height: 16),
        if (_phase == _Phase.loading) const SafetySkeleton(height: 128),
        if (_phase == _Phase.error)
          SafetyErrorBanner(key: const Key('error-banner'), message: _error, onRetry: _loadFirst),
        if (_phase == _Phase.ready && _summary != null) ..._readyChildren(_summary!),
      ],
    );
  }

  List<Widget> _readyChildren(RatingSummary s) {
    return <Widget>[
      RatingSummaryCard(s: s),
      const SizedBox(height: 16),
      _writeArea(),
      if (_formOpen)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: ReviewForm(
            key: ValueKey<String>('form-${_elig?.myReview?.id ?? 'new'}'),
            tournamentId: widget.tournamentId,
            existing: _elig?.myReview,
            api: _api,
            onCancel: () => setState(() => _formOpen = false),
            onSaved: () {
              setState(() => _formOpen = false);
              _loadFirst();
            },
          ),
        ),
      if (s.total > 0) _sortRow(),
      if (_items.isEmpty)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: const Text(
            'এখনো কোনো রিভিউ নেই।',
            textAlign: TextAlign.center,
            style: TextStyle(color: SafetyColors.grey),
          ),
        )
      else
        for (final r in _items) _reviewCard(r),
      if (_items.length < _total)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              key: const Key('load-more'),
              onPressed: _loadingMore ? null : _loadMore,
              child: Text(_loadingMore ? 'লোড হচ্ছে…' : 'আরও দেখুন'),
            ),
          ),
        ),
      if (_error.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(_error, style: const TextStyle(fontSize: 14, color: SafetyColors.red)),
        ),
    ];
  }

  Widget _sortRow() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          const Text('সাজান:', style: TextStyle(fontSize: 14, color: SafetyColors.grey)),
          const SizedBox(width: 8),
          DropdownButton<ReviewSort>(
            key: const Key('rv-sort'),
            value: _sort,
            items: <DropdownMenuItem<ReviewSort>>[
              for (final e in _kSorts)
                DropdownMenuItem<ReviewSort>(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) {
              if (v == null || v == _sort) return;
              setState(() => _sort = v);
              _loadFirst();
            },
          ),
        ],
      ),
    );
  }

  Widget _writeArea() {
    if (!widget.isLoggedIn) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 16),
        child: Text('রিভিউ দিতে লগইন করুন।', style: TextStyle(fontSize: 14, color: SafetyColors.grey)),
      );
    }
    final Eligibility? e = _elig;
    if (e == null || e.myReview != null) return const SizedBox.shrink();
    if (e.eligible) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(
            key: const Key('write-review'),
            style: FilledButton.styleFrom(backgroundColor: SafetyColors.emerald),
            onPressed: () => setState(() => _formOpen = true),
            child: const Text('রিভিউ লিখুন'),
          ),
        ),
      );
    }
    final String msg = _kReasons[e.reason] ?? '';
    if (msg.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(msg, style: const TextStyle(fontSize: 14, color: SafetyColors.grey)),
    );
  }

  Widget _avatar(ReviewItem r) {
    final String name = r.reviewerName;
    final Widget fallback = Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: SafetyColors.grey200, shape: BoxShape.circle),
      child: Text(
        name.isEmpty ? '?' : String.fromCharCode(name.runes.first),
        style: const TextStyle(fontSize: 14, color: SafetyColors.grey800),
      ),
    );
    final String? url = r.reviewerAvatar;
    if (url == null || url.isEmpty) return fallback;
    return ClipOval(
      child: Image.network(
        url,
        width: 36,
        height: 36,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stack) => fallback,
      ),
    );
  }

  Widget _reviewCard(ReviewItem r) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              _avatar(r),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: <Widget>[
                        Text(r.reviewerName, style: const TextStyle(fontWeight: FontWeight.w500)),
                        if (r.isVerifiedParticipant)
                          const SafetyPill(
                            'যাচাইকৃত অংশগ্রহণকারী',
                            background: SafetyColors.emerald100,
                            foreground: SafetyColors.emerald700,
                          ),
                      ],
                    ),
                    Text(
                      '${fmtDate(r.createdAt)}${r.edited ? ' · সম্পাদিত' : ''}',
                      style: const TextStyle(fontSize: 12, color: SafetyColors.grey),
                    ),
                  ],
                ),
              ),
              StarRating(value: r.rating, size: StarSize.sm),
            ],
          ),
          if (r.title != null && r.title!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(r.title!, style: const TextStyle(fontWeight: FontWeight.w500)),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(r.reviewText, style: const TextStyle(fontSize: 14)),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: <Widget>[
                if (r.isMine) ...<Widget>[
                  TextButton(
                    key: Key('edit-${r.id}'),
                    onPressed: () => setState(() => _formOpen = true),
                    child: const Text('এডিট', style: TextStyle(fontSize: 12)),
                  ),
                  TextButton(
                    key: Key('delete-${r.id}'),
                    style: TextButton.styleFrom(foregroundColor: SafetyColors.red),
                    onPressed: () => _remove(r.id),
                    child: const Text('মুছুন', style: TextStyle(fontSize: 12)),
                  ),
                ] else if (widget.isLoggedIn)
                  TextButton(
                    key: Key('report-${r.id}'),
                    style: TextButton.styleFrom(foregroundColor: SafetyColors.grey),
                    onPressed: () => showReportDialog(
                      context,
                      targetType: ReportTargetType.review,
                      targetId: r.id,
                      targetLabel: 'রিভিউ',
                      api: _api,
                    ),
                    child: const Text('রিপোর্ট', style: TextStyle(fontSize: 12)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const Map<String, String> _kReasons = <String, String>{
  'NOT_AUTHENTICATED': '',
  'NOT_COMPLETED': 'টুর্নামেন্ট শেষ হওয়ার পর রিভিউ দেওয়া যাবে।',
  'ORGANIZER_CANNOT_REVIEW': 'আয়োজক নিজের টুর্নামেন্টে রিভিউ দিতে পারেন না।',
  'REVIEW_WINDOW_CLOSED': 'রিভিউ দেওয়ার সময়সীমা শেষ হয়েছে।',
  'ACCOUNT_BLOCKED': 'এই মুহূর্তে রিভিউ দেওয়া যাচ্ছে না।',
};

/// Average + star distribution.
class RatingSummaryCard extends StatelessWidget {
  const RatingSummaryCard({super.key, required this.s});

  final RatingSummary s;

  @override
  Widget build(BuildContext context) {
    if (s.total == 0) {
      return const Text('এখনো রেটিং নেই।', style: TextStyle(color: SafetyColors.grey));
    }
    final Widget left = Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          s.average.toStringAsFixed(1),
          key: const Key('avg'),
          style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold),
        ),
        StarRating(value: s.average, size: StarSize.sm),
        const SizedBox(height: 4),
        Text('${s.total}টি রিভিউ', style: const TextStyle(fontSize: 14, color: SafetyColors.grey)),
      ],
    );
    final Widget right = Semantics(
      label: 'রেটিং বিতরণ',
      container: true,
      child: Column(
        children: <Widget>[
          for (final n in const <int>[5, 4, 3, 2, 1])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: _distRow(n),
            ),
        ],
      ),
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0x14808080),
        borderRadius: BorderRadius.circular(12),
      ),
      child: LayoutBuilder(
        builder: (context, cons) {
          if (cons.maxWidth >= 480) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                SizedBox(width: 144, child: left),
                const SizedBox(width: 16),
                Expanded(child: right),
              ],
            );
          }
          return Column(children: <Widget>[left, const SizedBox(height: 16), right]);
        },
      ),
    );
  }

  Widget _distRow(int n) {
    final int c = s.countFor(n);
    final int pct = (c / s.total * 100).round();
    return Row(
      children: <Widget>[
        SizedBox(width: 52, child: Text('$n স্টার', style: const TextStyle(fontSize: 14))),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: c / s.total,
              minHeight: 8,
              backgroundColor: SafetyColors.grey200,
              valueColor: const AlwaysStoppedAnimation<Color>(SafetyColors.amber),
            ),
          ),
        ),
        SizedBox(
          width: 80,
          child: Text(
            '$c ($pct%)',
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 14, color: SafetyColors.grey),
          ),
        ),
      ],
    );
  }
}

/// Write / edit form. Validation mirrors the server; the server stays the authority.
class ReviewForm extends StatefulWidget {
  const ReviewForm({
    super.key,
    required this.tournamentId,
    required this.existing,
    required this.onCancel,
    required this.onSaved,
    this.api,
  });

  final String tournamentId;
  final MyReview? existing;
  final VoidCallback onCancel;
  final VoidCallback onSaved;
  final SafetyApi? api;

  @override
  State<ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<ReviewForm> {
  late final SafetyApi _api = widget.api ?? safetyApi;
  late final TextEditingController _title = TextEditingController(text: widget.existing?.title ?? '');
  late final TextEditingController _text = TextEditingController(text: widget.existing?.reviewText ?? '');
  late int _rating = widget.existing?.rating ?? 0;
  bool _busy = false;
  bool _touched = false;
  String _error = '';

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  String get _textError {
    final len = _text.text.trim().length;
    if (len < Limits.reviewMin) return 'কমপক্ষে ${Limits.reviewMin} অক্ষর লিখুন';
    if (len > Limits.reviewMax) return 'সর্বোচ্চ ${Limits.reviewMax} অক্ষর';
    return '';
  }

  Future<void> _submit() async {
    setState(() => _touched = true);
    if (_rating == 0 || _textError.isNotEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final MyReview? existing = widget.existing;
      if (existing != null) {
        await _api.updateReview(existing.id, _rating, _title.text.trim(), _text.text.trim());
      } else {
        await _api.submitReview(widget.tournamentId, _rating, _title.text.trim(), _text.text.trim());
      }
      if (!mounted) return;
      widget.onSaved();
    } on SafetyError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final int len = _text.text.trim().length;
    final bool editing = widget.existing != null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SafetyColors.emerald100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          StarRating(value: _rating, enabled: !_busy, onChanged: (v) => setState(() => _rating = v)),
          if (_touched && _rating == 0)
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Text('রেটিং বেছে নিন', style: TextStyle(fontSize: 14, color: SafetyColors.red)),
            ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('review-title'),
            controller: _title,
            enabled: !_busy,
            maxLength: Limits.titleMax,
            decoration: const InputDecoration(
              labelText: 'শিরোনাম',
              hintText: 'শিরোনাম (ঐচ্ছিক)',
              counterText: '',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('review-text'),
            controller: _text,
            enabled: !_busy,
            minLines: 4,
            maxLines: 8,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'রিভিউ',
              hintText: 'আপনার অভিজ্ঞতা লিখুন',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Flexible(
                  child: Text(
                    _touched ? _textError : '',
                    key: const Key('review-text-error'),
                    style: const TextStyle(fontSize: 12, color: SafetyColors.red),
                  ),
                ),
                Text('$len/${Limits.reviewMax}', style: const TextStyle(fontSize: 12, color: SafetyColors.grey)),
              ],
            ),
          ),
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SafetyErrorBanner(key: const Key('error-banner'), message: _error),
            ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  key: const Key('review-cancel'),
                  onPressed: _busy ? null : widget.onCancel,
                  child: const Text('বাতিল'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  key: const Key('review-submit'),
                  style: FilledButton.styleFrom(backgroundColor: SafetyColors.emerald),
                  onPressed: _busy ? null : _submit,
                  child: Text(_busy ? 'জমা হচ্ছে…' : (editing ? 'আপডেট করুন' : 'রিভিউ জমা দিন')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
