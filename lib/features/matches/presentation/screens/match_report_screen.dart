import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../domain/match_models.dart';
import '../../l10n/match_strings.dart';
import '../providers/match_providers.dart';
import '../widgets/match_widgets.dart';

class MatchReportScreen extends ConsumerWidget {
  const MatchReportScreen({super.key, required this.matchId});
  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(matchDetailsProvider(matchId));
    return Scaffold(
      appBar: AppBar(title: Text(context.ms('match_report'))),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => ErrorRetry(
            message: context.ms('generic_error'),
            onRetry: () => ref.invalidate(matchDetailsProvider(matchId))),
        data: (m) {
          if (m == null) return Center(child: Text(context.ms('not_found')));
          final can = ref.watch(canManageMatchesProvider(m.tournamentId));
          if (can.isLoading) return const Center(child: CircularProgressIndicator());
          if (can.valueOrNull != true) return Center(child: Text(context.ms('permission_denied')));
          return _ReportForm(match: m);
        },
      ),
    );
  }
}

class _ReportForm extends ConsumerStatefulWidget {
  const _ReportForm({required this.match});
  final MatchEntity match;
  @override
  ConsumerState<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends ConsumerState<_ReportForm> {
  late final TextEditingController _title, _summary, _notes;
  List<String> _errors = const [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final r = widget.match.report;
    _title = TextEditingController(text: r?.title ?? '');
    _summary = TextEditingController(text: r?.summary ?? '');
    _notes = TextEditingController(text: r?.notes ?? '');
  }

  @override
  void dispose() {
    _title.dispose();
    _summary.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save(bool publish) async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await ref.read(matchActionsProvider).saveReport(widget.match,
        title: _title.text, summary: _summary.text, notes: _notes.text, publish: publish);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      setState(() => _errors = r.errors.map((e) => matchErrorText(context, e)).toList());
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.ms(r.match?.syncState == SyncState.synced ? 'report_saved' : 'offline_saved'))));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        ErrorList(_errors),
        TextField(
          controller: _title,
          maxLength: 120,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
              labelText: context.ms('report_title'), border: const OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _summary,
          maxLines: 6,
          maxLength: 5000,
          decoration: InputDecoration(
              labelText: context.ms('match_summary'),
              alignLabelWithHint: true,
              border: const OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _notes,
          maxLines: 4,
          maxLength: 5000,
          decoration: InputDecoration(
              labelText: context.ms('important_notes'),
              alignLabelWithHint: true,
              border: const OutlineInputBorder()),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: OutlinedButton(
                onPressed: _busy ? null : () => _save(false),
                child: Text(context.ms('save_draft'))),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton(
                onPressed: _busy ? null : () => _save(true),
                child: Text(context.ms('publish_report'))),
          ),
        ]),
        const SizedBox(height: 24),
      ],
    );
  }
}

class MatchHistoryScreen extends ConsumerWidget {
  const MatchHistoryScreen({super.key, required this.matchId});
  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(matchHistoryProvider(matchId));
    return Scaffold(
      appBar: AppBar(title: Text(context.ms('match_history'))),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => ErrorRetry(
            message: context.ms('generic_error'),
            onRetry: () => ref.invalidate(matchHistoryProvider(matchId))),
        data: (items) => items.isEmpty
            ? Center(child: Text(context.ms('no_history')))
            : ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final e = items[i];
                  final l = e.createdAt.toLocal();
                  return ListTile(
                    leading: const Icon(Icons.history),
                    title: Text(context.ms('h_${e.action}')),
                    subtitle: Text(
                        '${formatMatchDate(context, l)}  ${formatMatchTime(context, TimeOfDay.fromDateTime(l))}'),
                    trailing: e.isLocal ? Text(context.ms('sync_pending')) : null,
                  );
                },
              ),
      ),
    );
  }
}
