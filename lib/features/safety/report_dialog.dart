import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import 'api.dart';
import 'common.dart';
import 'types.dart';

const Map<ReportTargetType, String> kReportTitles = <ReportTargetType, String>{
  ReportTargetType.tournament: 'টুর্নামেন্ট রিপোর্ট করুন',
  ReportTargetType.user: 'ইউজার রিপোর্ট করুন',
  ReportTargetType.review: 'রিভিউ রিপোর্ট করুন',
};

enum _Phase { loading, idle, submitting, done, error }

/// Opens the report form as a bottom sheet.
Future<void> showReportDialog(
  BuildContext context, {
  required ReportTargetType targetType,
  required String targetId,
  String? targetLabel,
  SafetyApi? api,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => ReportDialog(
      targetType: targetType,
      targetId: targetId,
      targetLabel: targetLabel,
      api: api,
      onClose: () => Navigator.of(ctx).pop(),
    ),
  );
}

/// The report form itself. Text-only (no fake upload: no upload infrastructure assumed).
/// A fresh idempotency key is created every time this widget is opened, so a retry
/// after a network drop can never create a duplicate report.
class ReportDialog extends StatefulWidget {
  const ReportDialog({
    super.key,
    required this.targetType,
    required this.targetId,
    this.targetLabel,
    this.onClose,
    this.api,
    this.newIdempotencyKey,
  });

  final ReportTargetType targetType;
  final String targetId;
  final String? targetLabel;
  final VoidCallback? onClose;
  final SafetyApi? api;

  /// Only for tests.
  final String Function()? newIdempotencyKey;

  @override
  State<ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<ReportDialog> {
  late final SafetyApi _api = widget.api ?? safetyApi;
  final TextEditingController _desc = TextEditingController();

  List<ReportCategory> _cats = <ReportCategory>[];
  String _category = '';
  bool _newIncident = false;
  _Phase _phase = _Phase.loading;
  String _error = '';
  String _ref = '';
  bool _touched = false;
  late final String _idem;

  @override
  void initState() {
    super.initState();
    _idem = (widget.newIdempotencyKey ?? () => const Uuid().v4())();
    _loadCats();
  }

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  Future<void> _loadCats() async {
    setState(() {
      _phase = _Phase.loading;
      _error = '';
    });
    try {
      final c = await _api.categories(widget.targetType);
      if (!mounted) return;
      setState(() {
        _cats = c;
        _phase = _Phase.idle;
      });
    } on SafetyError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _phase = _Phase.error;
      });
    }
  }

  void _close() {
    final cb = widget.onClose;
    if (cb != null) {
      cb();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  String get _descError {
    final len = _desc.text.trim().length;
    if (len < Limits.reportMin) return 'কমপক্ষে ${Limits.reportMin} অক্ষর লিখুন';
    if (len > Limits.reportMax) return 'সর্বোচ্চ ${Limits.reportMax} অক্ষর';
    return '';
  }

  bool get _valid => _category.isNotEmpty && _descError.isEmpty;

  Future<void> _submit() async {
    setState(() => _touched = true);
    if (!_valid || _phase == _Phase.submitting) return;
    setState(() {
      _phase = _Phase.submitting;
      _error = '';
    });
    try {
      final r = await _api.submitReport(
        targetType: widget.targetType,
        targetId: widget.targetId,
        category: _category,
        description: _desc.text.trim(),
        idempotencyKey: _idem,
        newIncident: _newIncident,
      );
      if (!mounted) return;
      setState(() {
        _ref = r.referenceId;
        _phase = _Phase.done;
      });
    } on SafetyError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _phase = _Phase.idle;
      });
    }
  }

  Future<void> _copyRef() async {
    await Clipboard.setData(ClipboardData(text: _ref));
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('কপি হয়েছে')));
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final String? label = widget.targetLabel;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            kReportTitles[widget.targetType] ?? '',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          if (label != null && label.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(label, style: const TextStyle(fontSize: 13, color: SafetyColors.grey)),
            ),
          const SizedBox(height: 16),
          _body(),
        ],
      ),
    );
  }

  Widget _body() {
    if (_phase == _Phase.done) return _doneView();
    if (_phase == _Phase.loading) {
      return Column(
        children: <Widget>[
          for (var i = 0; i < 3; i++)
            const Padding(padding: EdgeInsets.only(bottom: 12), child: SafetySkeleton(height: 40)),
        ],
      );
    }
    if (_phase == _Phase.error) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SafetyErrorBanner(key: const Key('error-banner'), message: _error, onRetry: _loadCats),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(onPressed: _close, child: const Text('বাতিল')),
          ),
        ],
      );
    }
    return _form();
  }

  Widget _doneView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Semantics(
          liveRegion: true,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: SafetyColors.emerald50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'আপনার রিপোর্ট সফলভাবে জমা হয়েছে। Admin বিষয়টি পর্যালোচনা করবেন।',
              style: TextStyle(color: SafetyColors.emerald800),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            const Text('রেফারেন্স আইডি: ', style: TextStyle(fontSize: 14)),
            SelectableText(
              _ref,
              key: const Key('report-ref'),
              style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w600, fontSize: 14),
            ),
            TextButton(onPressed: _copyRef, child: const Text('কপি')),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const Key('report-ok'),
            style: FilledButton.styleFrom(backgroundColor: SafetyColors.emerald),
            onPressed: _close,
            child: const Text('ঠিক আছে'),
          ),
        ),
      ],
    );
  }

  Widget _catTile(ReportCategory c, bool submitting) {
    final bool selected = _category == c.key;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        button: true,
        checked: selected,
        inMutuallyExclusiveGroup: true,
        label: c.labelBn,
        excludeSemantics: true,
        child: InkWell(
          key: Key('cat-${c.key}'),
          borderRadius: BorderRadius.circular(8),
          onTap: submitting ? null : () => setState(() => _category = c.key),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: selected ? SafetyColors.emerald : Theme.of(context).dividerColor),
              color: selected ? const Color(0x1A059669) : null,
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                  size: 20,
                  color: selected ? SafetyColors.emerald : SafetyColors.grey,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(c.labelBn, style: const TextStyle(fontSize: 14))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _form() {
    final bool submitting = _phase == _Phase.submitting;
    final int len = _desc.text.trim().length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text('রিপোর্টের ধরন', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
        const SizedBox(height: 4),
        for (final c in _cats) _catTile(c, submitting),
        if (_touched && _category.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Text('একটি ধরন বেছে নিন', style: TextStyle(fontSize: 13, color: SafetyColors.red)),
          ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('report-description'),
          controller: _desc,
          enabled: !submitting,
          minLines: 5,
          maxLines: 8,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'বিস্তারিত লিখুন',
            hintText: 'কী সমস্যা হয়েছে তা পরিষ্কারভাবে লিখুন',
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
                  _touched ? _descError : '',
                  key: const Key('report-desc-error'),
                  style: const TextStyle(fontSize: 12, color: SafetyColors.red),
                ),
              ),
              Text('$len/${Limits.reportMax}', style: const TextStyle(fontSize: 12, color: SafetyColors.grey)),
            ],
          ),
        ),
        CheckboxListTile(
          value: _newIncident,
          onChanged: submitting ? null : (v) => setState(() => _newIncident = v ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text(
            'এটি আগের রিপোর্টের চেয়ে নতুন ঘটনা',
            style: TextStyle(fontSize: 14, color: SafetyColors.grey),
          ),
        ),
        if (_error.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SafetyErrorBanner(key: const Key('error-banner'), message: _error),
          ),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton(
                key: const Key('report-cancel'),
                onPressed: submitting ? null : _close,
                child: const Text('বাতিল'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                key: const Key('report-submit'),
                style: FilledButton.styleFrom(backgroundColor: SafetyColors.red),
                onPressed: submitting ? null : _submit,
                child: Text(submitting ? 'জমা হচ্ছে…' : 'রিপোর্ট জমা দিন'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Small secondary-style trigger. Place it away from Register/Join buttons.
class ReportButton extends StatelessWidget {
  const ReportButton({
    super.key,
    required this.targetType,
    required this.targetId,
    this.targetLabel,
    this.api,
  });

  final ReportTargetType targetType;
  final String targetId;
  final String? targetLabel;
  final SafetyApi? api;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () => showReportDialog(
        context,
        targetType: targetType,
        targetId: targetId,
        targetLabel: targetLabel,
        api: api,
      ),
      style: TextButton.styleFrom(foregroundColor: SafetyColors.grey),
      child: Text('🚩 ${kReportTitles[targetType] ?? ''}', style: const TextStyle(fontSize: 14)),
    );
  }
}
