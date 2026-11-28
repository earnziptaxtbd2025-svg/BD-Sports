import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../domain/match_models.dart';
import '../../l10n/match_strings.dart';
import '../providers/match_providers.dart';
import '../widgets/match_widgets.dart';
import '../../data/match_repository.dart';

class MatchListScreen extends ConsumerWidget {
  const MatchListScreen({super.key, required this.tournamentId});
  final String tournamentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(matchesForTournamentProvider(tournamentId));
    final canManage = ref.watch(canManageMatchesProvider(tournamentId)).valueOrNull ?? false;

    return Scaffold(
      appBar: AppBar(title: Text(context.ms('tournament_matches'))),
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/tournaments/$tournamentId/matches/new'),
              icon: const Icon(Icons.add),
              label: Text(context.ms('create_match')),
            )
          : null,
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorRetry(
          message: context.ms('generic_error'),
          onRetry: () => ref.invalidate(matchesForTournamentProvider(tournamentId)),
        ),
        data: (data) => RefreshIndicator(
          onRefresh: () async {
            await ref.read(matchActionsProvider).syncNow(tournamentId);
            await ref.read(matchesForTournamentProvider(tournamentId).future);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              if (data.fromCache) _Banner(context.ms('offline_banner')),
              if (data.pendingCount > 0)
                _Banner('${context.ms('sync_pending')}: ${data.pendingCount}'),
              _Header(data: data),
              if (data.matches.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(children: [
                    Icon(Icons.sports_soccer_outlined,
                        size: 56, color: Theme.of(context).colorScheme.outline),
                    const SizedBox(height: 12),
                    Text(context.ms('no_matches'),
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text(context.ms('no_fixture_hint'), textAlign: TextAlign.center),
                  ]),
                )
              else
                for (final m in data.matches)
                  MatchCard(
                    match: m,
                    onTap: () => context.push('/matches/${m.id}'),
                    onEdit: canManage ? () => context.push('/matches/${m.id}/edit') : null,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: cs.secondaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(text, style: TextStyle(color: cs.onSecondaryContainer)),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.data});
  final MatchListData data;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final tour = data.tournament;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (tour != null) ...[
          Text(tour.name, style: t.textTheme.titleLarge),
          Text('${context.ms('tournament_status')}: ${tour.status}',
              style: t.textTheme.bodySmall),
          const SizedBox(height: 10),
        ],
        Wrap(spacing: 8, runSpacing: 8, children: [
          _Stat(context.ms('total'), data.matches.length),
          for (final s in MatchStatus.values) _Stat(context.ms(s.name), data.countOf(s)),
        ]),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final int value;
  @override
  Widget build(BuildContext context) => Chip(
        visualDensity: VisualDensity.compact,
        label: Text('$label: $value'),
      );
}
