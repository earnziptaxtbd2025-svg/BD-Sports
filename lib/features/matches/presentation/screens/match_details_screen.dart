import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../domain/match_models.dart';
import '../../l10n/match_strings.dart';
import '../providers/match_providers.dart';
import '../widgets/match_widgets.dart';

class MatchDetailsScreen extends ConsumerStatefulWidget {
  const MatchDetailsScreen({super.key, required this.matchId});
  final String matchId;

  @override
  ConsumerState<MatchDetailsScreen> createState() => _MatchDetailsScreenState();
}

class _MatchDetailsScreenState extends ConsumerState<MatchDetailsScreen> {
  bool _busy = false;

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _setStatus(MatchEntity m, MatchStatus to) async {
    if (_busy) return;
    if (to == MatchStatus.completed) {
      final ok = await confirmDialog(context,
          title: context.ms('confirm_match_completion'),
          body: context.ms('confirm_complete_body'),
          okLabel: context.ms('enter_result'));
      if (ok && mounted) context.push('/matches/${m.id}/result');
      return;
    }
    if (to == MatchStatus.cancelled) {
      final ok = await confirmDialog(context,
          title: context.ms('confirm_cancellation'),
          body: context.ms('confirm_cancel_body'));
      if (!ok) return;
    }
    setState(() => _busy = true);
    final r = await ref.read(matchActionsProvider).changeStatus(m, to);
    if (!mounted) return;
    setState(() => _busy = false);
    _toast(r.ok
        ? context.ms(r.match?.syncState == SyncState.synced ? 'match_updated' : 'offline_saved')
        : matchErrorText(context, r.errors.first));
  }

  List<Widget> _statusActions(MatchEntity m) {
    final items = <(MatchStatus, String)>[
      if (m.status.canMoveTo(MatchStatus.ongoing)) (MatchStatus.ongoing, 'start_match'),
      if (m.status.canMoveTo(MatchStatus.completed)) (MatchStatus.completed, 'complete_match'),
      if (m.status.canMoveTo(MatchStatus.cancelled)) (MatchStatus.cancelled, 'cancel_match'),
      if (m.status == MatchStatus.cancelled) (MatchStatus.scheduled, 'reinstate'),
    ];
    return [
      for (final (s, key) in items)
        OutlinedButton(
          onPressed: _busy ? null : () => _setStatus(m, s),
          child: Text(context.ms(key)),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(matchDetailsProvider(widget.matchId));
    return async.when(
      loading: () => Scaffold(
          appBar: AppBar(), body: const Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
          appBar: AppBar(),
          body: ErrorRetry(
              message: context.ms('generic_error'),
              onRetry: () => ref.invalidate(matchDetailsProvider(widget.matchId)))),
      data: (m) {
        if (m == null) {
          return Scaffold(
              appBar: AppBar(), body: Center(child: Text(context.ms('not_found'))));
        }
        final canManage =
            ref.watch(canManageMatchesProvider(m.tournamentId)).valueOrNull ?? false;
        final tour = ref.watch(tournamentLiteProvider(m.tournamentId)).valueOrNull;
        return _body(context, m, canManage, tour?.name);
      },
    );
  }

  Widget _body(BuildContext context, MatchEntity m, bool canManage, String? tournamentName) {
    final t = Theme.of(context);
    final when = [
      if (m.scheduledDate != null) formatMatchDate(context, m.scheduledDate!),
      if (m.startTime != null) formatMatchTime(context, m.startTime!),
      if (m.endTime != null) '– ${formatMatchTime(context, m.endTime!)}',
    ].join('  ');
    final address = [m.venueAddress, m.area, m.district]
        .where((e) => (e ?? '').isNotEmpty)
        .join(', ');

    return Scaffold(
      appBar: AppBar(
        title: Text(matchNumberLabel(context, m.matchNumber)),
        actions: [
          IconButton(
            tooltip: context.ms('view_history'),
            icon: const Icon(Icons.history),
            onPressed: canManage ? () => context.push('/matches/${m.id}/history') : null,
          ),
          if (canManage)
            IconButton(
              tooltip: context.ms('edit_match'),
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push('/matches/${m.id}/edit'),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(matchDetailsProvider(widget.matchId)),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (tournamentName != null) Text(tournamentName, style: t.textTheme.titleMedium),
            Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if ((m.roundName ?? '').isNotEmpty) Text(m.roundName!),
              if ((m.groupName ?? '').isNotEmpty) Text('${context.ms('group')}: ${m.groupName}'),
              Text(context.ms(m.isManual ? 'manual_match' : 'fixture_match'),
                  style: t.textTheme.labelSmall),
              MatchStatusBadge(m.status),
              SyncChip(m.syncState),
            ]),
            if (m.syncState == SyncState.conflict)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(context.ms('conflict_msg'),
                    style: TextStyle(color: t.colorScheme.error)),
              ),
            const SizedBox(height: 16),
            Card(child: Padding(padding: const EdgeInsets.all(16), child: TeamsVersus(match: m))),
            if (m.result != null) _ResultCard(m: m),
            _Section(title: context.ms('match_date'), children: [
              Text(when.isEmpty ? '—' : when),
            ]),
            _Section(title: context.ms('map_location'), children: [
              Text((m.venueName ?? '').isEmpty ? '—' : m.venueName!, style: t.textTheme.titleSmall),
              if (address.isNotEmpty) Text(address),
              if ((m.venueDescription ?? '').isNotEmpty) Text(m.venueDescription!),
              const SizedBox(height: 8),
              if (m.hasMapData)
                OutlinedButton.icon(
                  icon: const Icon(Icons.map_outlined),
                  label: Text(context.ms('view_on_map')),
                  onPressed: () async {
                    final ok = await openMatchMap(m);
                    if (!ok && context.mounted) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(context.ms('no_map'))));
                    }
                  },
                )
              else
                Text(context.ms('no_map'), style: t.textTheme.bodySmall),
            ]),
            _Section(title: context.ms('referee_name'), children: [
              Text((m.refereeName ?? '').isEmpty ? '—' : m.refereeName!),
              if (canManage && (m.refereeContact ?? '').isNotEmpty)
                Text('${context.ms('referee_contact')}: ${m.refereeContact}  (${context.ms('private_info')})',
                    style: t.textTheme.bodySmall),
            ]),
            _Section(title: context.ms('match_report'), children: [
              if (m.report == null)
                Text(context.ms('no_report'))
              else ...[
                Text(m.report!.title, style: t.textTheme.titleSmall),
                const SizedBox(height: 4),
                Text(m.report!.summary),
                if ((m.report!.notes ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(m.report!.notes!, style: t.textTheme.bodySmall),
                ],
                if (canManage)
                  Text(context.ms(m.report!.isPublished ? 'published' : 'draft'),
                      style: t.textTheme.labelSmall),
              ],
            ]),
            if (canManage) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                ..._statusActions(m),
                if (m.status != MatchStatus.cancelled && !m.hasPlaceholderTeam)
                  FilledButton.tonal(
                    onPressed: () => context.push('/matches/${m.id}/result'),
                    child: Text(context.ms(m.result == null ? 'enter_result' : 'edit_result')),
                  ),
                if (m.status == MatchStatus.completed || m.report != null)
                  FilledButton.tonal(
                    onPressed: () => context.push('/matches/${m.id}/report'),
                    child: Text(context.ms(m.report == null ? 'match_report' : 'edit_report')),
                  ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: Theme.of(context)
                  .textTheme
                  .labelLarge
                  ?.copyWith(color: Theme.of(context).colorScheme.primary)),
          const SizedBox(height: 4),
          ...children,
        ]),
      );
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.m});
  final MatchEntity m;
  @override
  Widget build(BuildContext context) {
    final r = m.result!;
    final t = Theme.of(context);
    final cricket = r.sport == MatchSport.cricket;
    String side(int s, int? w, double? o) =>
        cricket ? '$s${w != null ? '/$w' : ''}${o != null ? ' ($o)' : ''}' : '$s';
    final winnerName = r.winnerTeamId == m.homeTeamId ? m.home?.name : m.away?.name;
    return Card(
      color: t.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Text(context.ms('final_score'), style: t.textTheme.labelLarge),
          const SizedBox(height: 4),
          Text(
              '${side(r.homeScore, r.homeWickets, r.homeOvers)}  -  ${side(r.awayScore, r.awayWickets, r.awayOvers)}',
              style: t.textTheme.headlineSmall),
          Text(r.isDraw ? context.ms('draw') : '${context.ms('winner')}: ${winnerName ?? '—'}'),
          if ((r.summary ?? '').isNotEmpty) Text(r.summary!, textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}
