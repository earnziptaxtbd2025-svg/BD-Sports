import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../api.dart';
import '../common.dart';
import '../types.dart';

const Map<String, String> _kStatusBn = <String, String>{
  'pending': 'পেন্ডিং',
  'under_review': 'রিভিউয়ে',
  'approved': 'অনুমোদিত',
  'rejected': 'প্রত্যাখ্যাত',
  'resolved': 'সমাধান হয়েছে',
};

const int _kPageSize = 20;

Color _priorityBg(String p) {
  switch (p) {
    case 'critical':
      return SafetyColors.red100;
    case 'high':
      return SafetyColors.orange100;
    case 'medium':
      return SafetyColors.blue100;
    default:
      return SafetyColors.grey100;
  }
}

Color _priorityFg(String p) {
  switch (p) {
    case 'critical':
      return SafetyColors.red700;
    case 'high':
      return SafetyColors.orange700;
    case 'medium':
      return SafetyColors.blue700;
    default:
      return SafetyColors.grey700;
  }
}

/// Context passed to [AdminReportsPage.renderActions].
class ReportActionContext {
  const ReportActionContext({required this.report, required this.target, required this.refresh});

  final ReportFull report;
  final Json? target;
  final VoidCallback refresh;
}

enum _Phase { loading, ready, error }

/// Admin report queue. Set [embedded] to true to get just the body (no Scaffold/AppBar).
class AdminReportsPage extends StatefulWidget {
  const AdminReportsPage({
    super.key,
    this.api,
    this.onOpenProfile,
    this.onOpenTournament,
    this.renderActions,
    this.embedded = false,
  });

  final SafetyApi? api;

  /// Enables profile links in the report details, e.g. (id) => Navigator.push(...)
  final void Function(String userId)? onOpenProfile;
  final void Function(String tournamentId)? onOpenTournament;

  /// Slot for your EXISTING Step 1.14 Block/Unblock / Tournament status controls (not rebuilt here).
  final Widget Function(BuildContext context, ReportActionContext ctx)? renderActions;
  final bool embedded;

  @override
  State<AdminReportsPage> createState() => _AdminReportsPageState();
}

class _AdminReportsPageState extends State<AdminReportsPage> {
  late final SafetyApi _api = widget.api ?? safetyApi;

  ReportSummary? _summary;
  List<AdminReportRow> _rows = <AdminReportRow>[];
  int _total = 0;
  int _page = 0;
  List<MapEntry<String, String>> _cats = <MapEntry<String, String>>[];

  String _category = '';
  String _status = '';
  String _type = '';
  String _priority = '';
  String _assigned = '';
  String _search = '';
  DateTime? _from;
  DateTime? _to;

  _Phase _phase = _Phase.loading;
  String _error = '';
  int _seq = 0;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _load();
    _loadCats();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final int seq = ++_seq;
    setState(() => _phase = _Phase.loading);
    try {
      final List<Object?> res = await Future.wait<Object?>(<Future<Object?>>[
        _api.admin.summary(),
        _api.admin.listReports(<String, dynamic>{
          'p_status': _status.isEmpty ? null : _status,
          'p_type': _type.isEmpty ? null : _type,
          'p_category': _category.isEmpty ? null : _category,
          'p_priority': _priority.isEmpty ? null : _priority,
          'p_search': _search.isEmpty ? null : _search,
          'p_assigned': _assigned.isEmpty ? null : _assigned,
          'p_from': _from == null
              ? null
              : DateTime.utc(_from!.year, _from!.month, _from!.day).toIso8601String(),
          'p_to': _to == null
              ? null
              : DateTime(_to!.year, _to!.month, _to!.day, 23, 59, 59).toUtc().toIso8601String(),
          'p_limit': _kPageSize,
          'p_offset': _page * _kPageSize,
        }),
      ]);
      if (!mounted || seq != _seq) return;
      final Paged<AdminReportRow> l = res[1] as Paged<AdminReportRow>;
      setState(() {
        _summary = res[0] as ReportSummary;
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

  Future<void> _loadCats() async {
    try {
      final all = await Future.wait(ReportTargetType.values.map((t) => _api.categories(t)));
      final Map<String, String> m = <String, String>{};
      for (final c in all.expand((x) => x)) {
        m.putIfAbsent(c.key, () => c.labelBn);
      }
      if (!mounted) return;
      setState(() => _cats = m.entries.toList());
    } catch (_) {
      if (!mounted) return;
      setState(() => _cats = <MapEntry<String, String>>[]);
    }
  }

  void _filter(VoidCallback change) {
    setState(() {
      change();
      _page = 0;
    });
    _load();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      _filter(() => _search = v.trim());
    });
  }

  Future<void> _pickDate({required bool from}) async {
    final DateTime now = DateTime.now();
    final DateTime? d = await showDatePicker(
      context: context,
      initialDate: (from ? _from : _to) ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d == null || !mounted) return;
    _filter(() {
      if (from) {
        _from = d;
      } else {
        _to = d;
      }
    });
  }

  Future<void> _open(String id) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReportDetailPage(
          id: id,
          api: _api,
          onChanged: () {
            _load();
          },
          onOpenProfile: widget.onOpenProfile,
          onOpenTournament: widget.onOpenTournament,
          renderActions: widget.renderActions,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget body = _bodyList();
    if (widget.embedded) return body;
    return Scaffold(appBar: AppBar(title: const Text('Safety / Reports')), body: body);
  }

  Widget _bodyList() {
    final s = _summary;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        if (s != null) ..._summaryWidgets(s),
        _filters(),
        const SizedBox(height: 16),
        if (_phase == _Phase.loading) const SafetySkeleton(height: 160),
        if (_phase == _Phase.error)
          SafetyErrorBanner(key: const Key('error-banner'), message: _error, onRetry: _load),
        if (_phase == _Phase.ready && _rows.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Theme.of(context).dividerColor),
            ),
            child: const Text(
              'কোনো রিপোর্ট নেই।',
              textAlign: TextAlign.center,
              style: TextStyle(color: SafetyColors.grey),
            ),
          ),
        if (_phase == _Phase.ready && _rows.isNotEmpty)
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
  }

  List<Widget> _summaryWidgets(ReportSummary s) {
    final List<MapEntry<String, int>> cards = <MapEntry<String, int>>[
      MapEntry<String, int>('মোট', s.total),
      MapEntry<String, int>('পেন্ডিং', s.pending),
      MapEntry<String, int>('রিভিউয়ে', s.underReview),
      MapEntry<String, int>('অনুমোদিত', s.approved),
      MapEntry<String, int>('প্রত্যাখ্যাত', s.rejected),
      MapEntry<String, int>('সমাধান', s.resolved),
      MapEntry<String, int>('জরুরি (খোলা)', s.highPriorityOpen),
      MapEntry<String, int>('নজর দরকার', s.needsAttentionTargets),
    ];
    final String oldest = s.oldestPendingAt == null ? '—' : fmtDateShort(s.oldestPendingAt!);
    final String avg = s.avgResolutionHours == null ? '—' : '${s.avgResolutionHours}';
    return <Widget>[
      LayoutBuilder(
        builder: (context, cons) {
          final int cols = cons.maxWidth >= 600 ? 4 : 2;
          final double w = (cons.maxWidth - 8 * (cols - 1)) / cols;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final c in cards)
                SizedBox(
                  width: w,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Theme.of(context).dividerColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(c.key, style: const TextStyle(fontSize: 12, color: SafetyColors.grey)),
                        Text('${c.value}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      const SizedBox(height: 8),
      Text(
        'সবচেয়ে পুরনো পেন্ডিং: $oldest · গড় সমাধান: $avg ঘণ্টা',
        style: const TextStyle(fontSize: 12, color: SafetyColors.grey),
      ),
      if (s.byCategory.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            'শীর্ষ ক্যাটেগরি: ${s.byCategory.take(5).map((c) => '${c.category} (${c.count})').join(' · ')}',
            style: const TextStyle(fontSize: 12, color: SafetyColors.grey),
          ),
        ),
      const SizedBox(height: 16),
    ];
  }

  Widget _filters() {
    Widget sized(Widget child, [double width = 170]) => SizedBox(width: width, child: child);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        sized(
          TextField(
            key: const Key('report-search'),
            onChanged: _onSearch,
            decoration: const InputDecoration(
              labelText: 'সার্চ',
              hintText: 'Report ID / Reporter ID / Target ID',
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
          352,
        ),
        sized(
          SafetyDropdown(
            key: const Key('f-status'),
            label: 'স্ট্যাটাস',
            value: _status,
            options: _kStatusBn.entries.toList(),
            onChanged: (v) => _filter(() => _status = v),
          ),
        ),
        sized(
          SafetyDropdown(
            key: const Key('f-type'),
            label: 'ধরন',
            value: _type,
            options: const <MapEntry<String, String>>[
              MapEntry<String, String>('tournament', 'টুর্নামেন্ট'),
              MapEntry<String, String>('user', 'ইউজার'),
              MapEntry<String, String>('review', 'রিভিউ'),
            ],
            onChanged: (v) => _filter(() => _type = v),
          ),
        ),
        sized(
          SafetyDropdown(
            key: const Key('f-category'),
            label: 'ক্যাটেগরি',
            value: _category,
            options: _cats,
            onChanged: (v) => _filter(() => _category = v),
          ),
        ),
        sized(
          SafetyDropdown(
            key: const Key('f-priority'),
            label: 'প্রায়োরিটি',
            value: _priority,
            options: const <MapEntry<String, String>>[
              MapEntry<String, String>('critical', 'Critical'),
              MapEntry<String, String>('high', 'High'),
              MapEntry<String, String>('medium', 'Medium'),
              MapEntry<String, String>('low', 'Low'),
            ],
            onChanged: (v) => _filter(() => _priority = v),
          ),
        ),
        sized(
          SafetyDropdown(
            key: const Key('f-assigned'),
            label: 'অ্যাসাইন',
            value: _assigned,
            options: const <MapEntry<String, String>>[
              MapEntry<String, String>('me', 'আমার'),
              MapEntry<String, String>('unassigned', 'কেউ নেয়নি'),
            ],
            onChanged: (v) => _filter(() => _assigned = v),
          ),
        ),
        sized(_dateButton(from: true)),
        sized(_dateButton(from: false)),
      ],
    );
  }

  Widget _dateButton({required bool from}) {
    final DateTime? d = from ? _from : _to;
    final String label = from ? 'শুরু' : 'শেষ';
    return Row(
      children: <Widget>[
        Expanded(
          child: OutlinedButton(
            key: Key(from ? 'f-from' : 'f-to'),
            onPressed: () => _pickDate(from: from),
            child: Text(d == null ? label : '$label: ${fmtInputDate(d)}', overflow: TextOverflow.ellipsis),
          ),
        ),
        if (d != null)
          IconButton(
            tooltip: 'মুছুন',
            icon: const Icon(Icons.close, size: 18),
            onPressed: () => _filter(() {
              if (from) {
                _from = null;
              } else {
                _to = null;
              }
            }),
          ),
      ],
    );
  }

  Widget _rowTile(AdminReportRow r) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        key: Key('row-${r.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => _open(r.id),
        child: Container(
          width: double.infinity,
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
                  Text(
                    r.referenceId,
                    style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  SafetyPill(r.priority, background: _priorityBg(r.priority), foreground: _priorityFg(r.priority)),
                  SafetyPill(_kStatusBn[r.status] ?? r.status),
                  if (r.needsAttention)
                    const SafetyPill(
                      '⚠ নজর দরকার',
                      background: SafetyColors.amber100,
                      foreground: SafetyColors.amber800,
                    ),
                  if (r.assignedTo != null)
                    const Text('অ্যাসাইনড', style: TextStyle(fontSize: 12, color: SafetyColors.grey)),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${r.targetType} · ${r.categoryKey} · ${r.targetLabel ?? r.targetId}',
                style: const TextStyle(fontSize: 14),
              ),
              Text(
                'রিপোর্টার: ${r.reporterName ?? r.reporterId} · ${fmtDateTime(r.createdAt)}',
                style: const TextStyle(fontSize: 12, color: SafetyColors.grey),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ===========================================================================
// Report detail (a full page that is pushed on top of the list)
// ===========================================================================
class ReportDetailPage extends StatefulWidget {
  const ReportDetailPage({
    super.key,
    required this.id,
    required this.onChanged,
    this.api,
    this.onOpenProfile,
    this.onOpenTournament,
    this.renderActions,
  });

  final String id;
  final VoidCallback onChanged;
  final SafetyApi? api;
  final void Function(String userId)? onOpenProfile;
  final void Function(String tournamentId)? onOpenTournament;
  final Widget Function(BuildContext context, ReportActionContext ctx)? renderActions;

  @override
  State<ReportDetailPage> createState() => _ReportDetailPageState();
}

class _ReportDetailPageState extends State<ReportDetailPage> {
  late final SafetyApi _api = widget.api ?? safetyApi;
  final TextEditingController _reason = TextEditingController();
  final TextEditingController _note = TextEditingController();

  AdminReportDetail? _d;
  String _err = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reason.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final d = await _api.admin.getReport(widget.id);
      if (!mounted) return;
      setState(() {
        _d = d;
        _err = '';
      });
    } on SafetyError catch (e) {
      if (!mounted) return;
      setState(() => _err = e.message);
    }
  }

  Future<void> _act(
    Future<void> Function() fn, {
    String? confirmMsg,
    bool clearReason = true,
  }) async {
    if (confirmMsg != null) {
      final bool ok = await confirmDialog(context, confirmMsg);
      if (!ok || !mounted) return;
    }
    setState(() {
      _busy = true;
      _err = '';
    });
    try {
      await fn();
      if (clearReason) _reason.clear();
      await _load();
      widget.onChanged();
    } on SafetyError catch (e) {
      if (!mounted) return;
      setState(() => _err = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setStatus(ReportFull r, String status, [String? confirmMsg]) {
    return _act(
      () async {
        await _api.admin.setStatus(r.id, status, _reason.text, r.version);
      },
      confirmMsg: confirmMsg,
    );
  }

  VoidCallback? _profile(String? id) {
    final cb = widget.onOpenProfile;
    if (cb == null || id == null || id.isEmpty) return null;
    return () => cb(id);
  }

  VoidCallback? _tournament(String? id) {
    final cb = widget.onOpenTournament;
    if (cb == null || id == null || id.isEmpty) return null;
    return () => cb(id);
  }

  Widget _link(String label, VoidCallback? onTap) {
    if (onTap == null) return const SizedBox.shrink();
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.only(right: 12),
        minimumSize: const Size(0, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        alignment: Alignment.centerLeft,
      ),
      child: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }

  Widget _json(Object? o) {
    if (o == null) return const Text('— (পাওয়া যায়নি / মুছে ফেলা হয়েছে)');
    final String text = const JsonEncoder.withIndent('  ').convert(o);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: const Color(0x14808080), borderRadius: BorderRadius.circular(4)),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SelectableText(text, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'বন্ধ করুন',
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(d?.report.referenceId ?? 'রিপোর্ট বিস্তারিত'),
      ),
      body: d == null
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                if (_err.isNotEmpty) SafetyErrorBanner(key: const Key('error-banner'), message: _err, onRetry: _load),
                if (_err.isEmpty) const SafetySkeleton(height: 160),
              ],
            )
          : _content(d),
    );
  }

  Widget _content(AdminReportDetail d) {
    final ReportFull r = d.report;
    final Json? tc = d.targetCurrent;
    final bool isFinal = r.status == 'resolved' || r.status == 'rejected';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        if (_err.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SafetyErrorBanner(key: const Key('error-banner'), message: _err),
          ),
        SafetyBlock(
          title: 'রিপোর্টার',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(d.reporterName ?? '—'),
                  SelectableText(
                    r.reporterId,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: SafetyColors.grey),
                  ),
                  _link('প্রোফাইল', _profile(r.reporterId)),
                ],
              ),
              Text(
                'জমার সময়: ${fmtDateTime(r.createdAt)}',
                style: const TextStyle(fontSize: 12, color: SafetyColors.grey),
              ),
            ],
          ),
        ),
        SafetyBlock(
          title: 'রিপোর্টকৃত বিষয় (এখন)',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _json(tc),
              Wrap(
                children: <Widget>[
                  if (r.targetType == 'tournament') ...<Widget>[
                    _link('টুর্নামেন্ট', _tournament(r.targetId)),
                    _link(
                      'আয়োজকের প্রোফাইল (${tc?['organizer_name'] ?? '—'})',
                      _profile(tc?['organizer_id']?.toString()),
                    ),
                  ],
                  if (r.targetType == 'user') _link('ইউজারের প্রোফাইল', _profile(r.targetId)),
                  if (r.targetType == 'review') ...<Widget>[
                    _link('টুর্নামেন্ট', _tournament(tc?['tournament_id']?.toString())),
                    _link('রিভিউয়ারের প্রোফাইল', _profile(tc?['user_id']?.toString())),
                  ],
                ],
              ),
            ],
          ),
        ),
        SafetyBlock(title: 'রিপোর্টের সময়ের তথ্য (Snapshot)', child: _json(r.targetSnapshot)),
        SafetyBlock(
          title: 'রিপোর্ট',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('ধরন: ${r.targetType}/${r.categoryKey} · স্ট্যাটাস: ${r.status} · প্রায়োরিটি: ${r.priority}'),
              const SizedBox(height: 4),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0x14808080),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: SelectableText(r.description),
              ),
              const SizedBox(height: 4),
              Text(
                '${d.distinctReporters} জন আলাদা ব্যক্তি এই বিষয়ে রিপোর্ট করেছেন',
                style: const TextStyle(fontSize: 12, color: SafetyColors.grey),
              ),
            ],
          ),
        ),
        if (r.decisionReason != null && r.decisionReason!.isNotEmpty)
          SafetyBlock(title: 'সিদ্ধান্তের কারণ', child: Text(r.decisionReason!)),
        if (r.resolutionNote != null && r.resolutionNote!.isNotEmpty)
          SafetyBlock(title: 'Resolution Note', child: Text(r.resolutionNote!)),
        SafetyBlock(
          title: 'একই বিষয়ে অন্য রিপোর্ট (${d.history.length})',
          child: d.history.isEmpty
              ? const Text('—')
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (final h in d.history) Text('• ${h.referenceId} · ${h.category} · ${h.status}'),
                  ],
                ),
        ),
        SafetyBlock(
          title: 'Internal Notes',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final n in d.notes)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 4),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: SafetyColors.yellow50, borderRadius: BorderRadius.circular(4)),
                  child: Text(n.note, style: const TextStyle(color: SafetyColors.grey800)),
                ),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      key: const Key('note-field'),
                      controller: _note,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'নোট লিখুন',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    key: const Key('note-add'),
                    onPressed: (_busy || _note.text.trim().length < 2)
                        ? null
                        : () => _act(
                              () async {
                                await _api.admin.addNote(r.id, _note.text);
                                _note.clear();
                              },
                              clearReason: false,
                            ),
                    child: const Text('যোগ'),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (!isFinal) _actionPanel(r),
        if (widget.renderActions != null)
          widget.renderActions!(
            context,
            ReportActionContext(
              report: r,
              target: tc,
              refresh: () {
                _load();
                widget.onChanged();
              },
            ),
          ),
      ],
    );
  }

  Widget _actionPanel(ReportFull r) {
    final bool reasonOk = _reason.text.trim().length >= 10;
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Align(
            alignment: Alignment.centerLeft,
            child: r.assignedTo == null
                ? OutlinedButton(
                    key: const Key('claim'),
                    onPressed: _busy
                        ? null
                        : () => _act(() async {
                              await _api.admin.claim(r.id);
                            }, clearReason: false),
                    child: const Text('আমি নিচ্ছি'),
                  )
                : OutlinedButton(
                    key: const Key('release'),
                    onPressed: _busy
                        ? null
                        : () => _act(() async {
                              await _api.admin.claim(r.id, release: true);
                            }, clearReason: false),
                    child: const Text('ছেড়ে দিন'),
                  ),
          ),
          const SizedBox(height: 8),
          if (r.status == 'pending')
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('to-under-review'),
                style: FilledButton.styleFrom(backgroundColor: SafetyColors.blue),
                onPressed: _busy ? null : () => _setStatus(r, 'under_review'),
                child: const Text('Under Review করুন'),
              ),
            ),
          if (r.status != 'pending') ...<Widget>[
            TextField(
              key: const Key('reason-field'),
              controller: _reason,
              minLines: 3,
              maxLines: 6,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'কারণ',
                hintText: r.status == 'approved'
                    ? 'Resolution Note (কমপক্ষে ১০ অক্ষর)'
                    : 'সিদ্ধান্তের কারণ (কমপক্ষে ১০ অক্ষর)',
                alignLabelWithHint: true,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                if (r.status == 'under_review') ...<Widget>[
                  Expanded(
                    child: FilledButton(
                      key: const Key('approve'),
                      style: FilledButton.styleFrom(backgroundColor: SafetyColors.emerald),
                      onPressed: (_busy || !reasonOk)
                          ? null
                          : () => _setStatus(
                                r,
                                'approved',
                                'রিপোর্ট Approve করবেন? এতে কাউকে অটো-ব্লক বা ডিলিট করা হবে না।',
                              ),
                      child: const Text('Approve'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      key: const Key('reject'),
                      style: FilledButton.styleFrom(backgroundColor: SafetyColors.red),
                      onPressed: (_busy || !reasonOk)
                          ? null
                          : () => _setStatus(r, 'rejected', 'রিপোর্ট Reject করবেন? এটি চূড়ান্ত।'),
                      child: const Text('Reject'),
                    ),
                  ),
                ],
                if (r.status == 'approved')
                  Expanded(
                    child: FilledButton(
                      key: const Key('resolve'),
                      style: FilledButton.styleFrom(backgroundColor: SafetyColors.grey800),
                      onPressed: (_busy || !reasonOk) ? null : () => _setStatus(r, 'resolved', 'রিপোর্ট Resolved করবেন?'),
                      child: const Text('Resolve'),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'ব্লক/আনব্লক বা টুর্নামেন্ট স্ট্যাটাস পরিবর্তন বিদ্যমান Admin Panel থেকে আলাদাভাবে করুন।',
              style: TextStyle(fontSize: 12, color: SafetyColors.grey),
            ),
          ],
        ],
      ),
    );
  }
}
