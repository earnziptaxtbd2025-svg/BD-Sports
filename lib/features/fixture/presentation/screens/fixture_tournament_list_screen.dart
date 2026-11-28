import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../application/fixture_providers.dart';
import '../../routes/fixture_route_paths.dart';
import '../fixture_ui_kit.dart';
import '../l10n/fixture_strings.dart';

/// Screen ID: tournament.fixture.select
class FixtureTournamentListScreen extends ConsumerWidget {
  const FixtureTournamentListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = FixtureStrings.of(context);
    final async = ref.watch(fixtureTournamentsProvider);
    final demo = ref.watch(fixtureDemoModeProvider);
    return FxScaffold(
      title: s.t('fixture.title'),
      showDemoBanner: demo,
      onBack: () => context.canPop() ? context.pop() : null,
      body: async.when(
        loading: () => const FxStateView.loading(),
        error: (_, __) => FxStateView(
          icon: Icons.cloud_off_outlined,
          title: s.t('fixture.error.failed.title'),
          message: s.t('fixture.error.failed.body'),
          actionLabel: s.t('fixture.retry'),
          onAction: () => ref.invalidate(fixtureTournamentsProvider),
        ),
        data: (list) {
          if (list.isEmpty) {
            return FxStateView(
              icon: Icons.emoji_events_outlined,
              title: s.t('fixture.tournaments.empty'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(FxSpace.lg),
            itemCount: list.length + 1,
            separatorBuilder: (_, __) => const SizedBox(height: FxSpace.sm),
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: FxSpace.sm),
                  child: Text(s.t('fixture.tournaments.subtitle')),
                );
              }
              final t = list[i - 1];
              return FxCard(
                key: ValueKey<String>('tournament-${t.id}'),
                onTap: () => context.push(FixturePaths.dashboard(t.id)),
                semanticsLabel: t.name,
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.emoji_events_outlined),
                    const SizedBox(width: FxSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(t.name, style: Theme.of(context).textTheme.titleSmall),
                          Text(s.t('fixture.tournaments.teams', {'n': t.approvedTeams}),
                              style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
