import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../domain/match_models.dart';
import '../../domain/match_validators.dart';
import '../../l10n/match_strings.dart';
import '../providers/match_providers.dart';
import '../widgets/match_widgets.dart';

class MatchResultScreen extends ConsumerWidget {
  const MatchResultScreen({super.key, required this.matchId});
  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(matchDetailsProvider(matchId));
    return Scaffold(
      appBar: AppBar(title: Text(context.ms('enter_result'))),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => ErrorRetry(
            message: context.ms('generic_error'),
            onRetry: () => ref.invalidate(matchDetailsProvider(matchId))),
        data: (m) {
          if (m == null) return Center(child: Text(context.ms('not_found')));
          final tour = ref.watch(tournamentLiteProvider(m.tournamentId));
          final can = ref.watch(canManageMatchesProvider(m.tournamentId));
          if (tour.isLoading || can.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (can.valueOrNull != true) return Center(child: Text(context.ms('permission_denied')));
          return _ResultForm(
              match: m, sport: tour.valueOrNull?.sport ?? m.result?.sport ?? MatchSport.football);
        },
      ),
    );
  }
}

class _ResultForm extends ConsumerStatefulWidget {
  const _ResultForm({required this.match, required this.sport});
  final MatchEntity match;
  final MatchSport sport;
  @override
  ConsumerState<_ResultForm> createState() => _ResultFormState();
}

class _ResultFormState extends ConsumerState<_ResultForm> {
  late final TextEditingController _hs, _as, _hw, _aw, _ho, _ao, _summary;
  String? _winner; // team id, or null when draw
  bool _draw = false;
  List<String> _errors = const [];
  bool _busy = false;

  bool get _cricket => widget.sport == MatchSport.cricket;
  MatchEntity get _m => widget.match;

  @override
  void initState() {
    super.initState();
    final r = _m.result;
    String t(Object? v) => v?.toString() ?? '';
    _hs = TextEditingController(text: t(r?.homeScore));
    _as = TextEditingController(text: t(r?.awayScore));
    _hw = TextEditingController(text: t(r?.homeWickets));
    _aw = TextEditingController(text: t(r?.awayWickets));
    _ho = TextEditingController(text: t(r?.homeOvers));
    _ao = TextEditingController(text: t(r?.awayOvers));
    _summary = TextEditingController(text: t(r?.summary));
    _winner = r?.winnerTeamId;
    _draw = r?.isDraw ?? false;
  }

  @override
  void dispose() {
    for (final c in [_hs, _as, _hw, _aw, _ho, _ao, _summary]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _int(TextEditingController c) => int.tryParse(c.text.trim());
  double? _dbl(TextEditingController c) => double.tryParse(c.text.trim());

  void _autoFootball() {
    if (_cricket) return;
    final h = _int(_hs), a = _int(_as);
    if (h == null || a == null) return;
    final o = MatchValidators.footballOutcome(h, a, _m.homeTeamId, _m.awayTeamId);
    setState(() {
      _winner = o.winnerId;
      _draw = o.isDraw;
    });
  }

  String _autoSummary() {
    final h = _m.home?.name ?? '', a = _m.away?.name ?? '';
    final hs = _hs.text.trim(), as_ = _as.text.trim();
    final score = _cricket
        ? '$h: $hs${_hw.text.isNotEmpty ? '/${_hw.text}' : ''}  |  $a: $as_${_aw.text.isNotEmpty ? '/${_aw.text}' : ''}'
        : '$h $hs - $as_ $a';
    if (_draw) return '$score — ${context.ms('draw')}';
    final w = _winner == _m.homeTeamId ? h : (_winner == _m.awayTeamId ? a : '');
    return w.isEmpty ? score : '$score — $w ${context.ms('won_suffix')}';
  }

  Future<void> _save() async {
    if (_busy) return;
    final hs = _int(_hs), as_ = _int(_as);
    if (hs == null || as_ == null || hs < 0 || as_ < 0) {
      setState(() => _errors = [context.ms('invalid_score')]);
      return;
    }
    final result = MatchResult(
      matchId: _m.id,
      sport: widget.sport,
      homeScore: hs,
      awayScore: as_,
      homeWickets: _cricket ? _int(_hw) : null,
      awayWickets: _cricket ? _int(_aw) : null,
      homeOvers: _cricket ? _dbl(_ho) : null,
      awayOvers: _cricket ? _dbl(_ao) : null,
      winnerTeamId: _draw ? null : _winner,
      isDraw: _draw,
      summary: _summary.text.trim().isEmpty ? _autoSummary() : _summary.text.trim(),
    );
    final errs = MatchValidators.result(result, homeId: _m.homeTeamId, awayId: _m.awayTeamId);
    if (errs.isNotEmpty) {
      setState(() => _errors = {for (final e in errs) matchErrorText(context, e)}.toList());
      return;
    }
    setState(() => _errors = const []);
    final ok = await confirmDialog(context,
        title: context.ms('confirm_result_submission'),
        body: '${result.summary}\n\n${context.ms('confirm_result_body')}');
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final r = await ref.read(matchActionsProvider).saveResult(_m, result);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      setState(() => _errors = r.errors.map((e) => matchErrorText(context, e)).toList());
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(context.ms(r.match?.syncState == SyncState.synced ? 'result_saved' : 'offline_saved'))));
    context.pop();
  }

  Widget _num(TextEditingController c, String label, {bool decimal = false, VoidCallback? onChanged}) =>
      Expanded(
        child: TextField(
          controller: c,
          keyboardType: TextInputType.numberWithOptions(decimal: decimal),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(decimal ? r'[0-9.]' : r'[0-9]'))],
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          onChanged: (_) => onChanged?.call(),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final scoreLabel = context.ms(_cricket ? 'runs' : 'goals');
    return ListView(
      padding: const EdgeInsets.all(16),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        ErrorList(_errors),
        Card(child: Padding(padding: const EdgeInsets.all(12), child: TeamsVersus(match: _m))),
        const SizedBox(height: 12),
        Text(context.ms('final_score'), style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Row(children: [
          _num(_hs, '${_m.home?.name ?? context.ms('team_a')} · $scoreLabel', onChanged: _autoFootball),
          const SizedBox(width: 8),
          _num(_as, '${_m.away?.name ?? context.ms('team_b')} · $scoreLabel', onChanged: _autoFootball),
        ]),
        if (_cricket) ...[
          const SizedBox(height: 8),
          Row(children: [
            _num(_hw, context.ms('wickets')),
            const SizedBox(width: 8),
            _num(_aw, context.ms('wickets')),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            _num(_ho, context.ms('overs'), decimal: true),
            const SizedBox(width: 8),
            _num(_ao, context.ms('overs'), decimal: true),
          ]),
        ],
        const SizedBox(height: 16),
        Text(context.ms('winner'), style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: 'home', label: Text(_m.home?.name ?? context.ms('team_a'), overflow: TextOverflow.ellipsis)),
            ButtonSegment(value: 'draw', label: Text(context.ms(_cricket ? 'tie_no_result' : 'draw'), overflow: TextOverflow.ellipsis)),
            ButtonSegment(value: 'away', label: Text(_m.away?.name ?? context.ms('team_b'), overflow: TextOverflow.ellipsis)),
          ],
          selected: {_draw ? 'draw' : (_winner == _m.homeTeamId && _winner != null ? 'home' : (_winner == _m.awayTeamId && _winner != null ? 'away' : ''))}
              .where((e) => e.isNotEmpty)
              .toSet(),
          emptySelectionAllowed: true,
          onSelectionChanged: (s) => setState(() {
            final v = s.isEmpty ? '' : s.first;
            _draw = v == 'draw';
            _winner = v == 'home' ? _m.homeTeamId : (v == 'away' ? _m.awayTeamId : null);
          }),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _summary,
          maxLines: 2,
          decoration: InputDecoration(
              labelText: context.ms('result_summary'),
              helperText: _autoSummary(),
              border: const OutlineInputBorder()),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(context.ms('save_result')),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
