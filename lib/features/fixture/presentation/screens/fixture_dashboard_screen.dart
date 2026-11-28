import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../data/fixture_data_models.dart';
import '../../routes/fixture_route_paths.dart';
import '../fixture_ui_kit.dart';
import '../l10n/fixture_strings.dart';
import '../widgets/plan_views.dart';
import 'fixture_gate.dart';

/// Screen A. Screen ID: tournament.fixture
class FixtureDashboardScreen extends StatelessWidget {
  const FixtureDashboardScreen({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  Widget build(BuildContext context) {
    final s = FixtureStrings.of(context);
    return FixtureGate(
      tournamentId: tournamentId,
      title: s.t('fixture.dashboard.title'),
      fallbackPath: FixturePaths.select,
      body: (context, state, controller) {
        final t = state.tournament;
        final existing = state.existing;
        return RefreshIndicator(
          onRefresh: controller.refreshSync,
          child: ListView(
            padding: const EdgeInsets.all(FxSpace.lg),
            physics: const AlwaysScrollableScrollPhysics(),
            children: <Widget>[
              if (t != null)
                FxCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(t.name, style: Theme.of(context).textTheme.titleMedium),
                      if (t.location != null) Text(t.location!),
                      const SizedBox(height: FxSpace.sm),
                      Wrap(
                        spacing: FxSpace.sm,
                        runSpacing: FxSpace.sm,
                        children: <Widget>[
                          FxBadge(
                            label:
                                '${s.t('fixture.dashboard.teams')}: ${s.number(state.eligible.length)}',
                            icon: Icons.groups_outlined,
                          ),
                          if (existing != null) SyncChip(info: state.sync),
                        ],
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: FxSpace.lg),
              if (existing == null) ...<Widget>[
                FxStateView(
                  icon: Icons.account_tree_outlined,
                  title: s.t('fixture.dashboard.noFixture'),
                  message: s.t('fixture.dashboard.noFixtureBody'),
                ),
              ] else ...<Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(s.t('fixture.dashboard.hasFixture'),
                          style: Theme.of(context).textTheme.titleSmall),
                    ),
                    FxBadge(
                      label: s.t('fixture.dashboard.version', {'n': existing.fixture.version}),
                      tone: FxBadgeTone.success,
                    ),
                  ],
                ),
                const SizedBox(height: FxSpace.sm),
                SummaryCard(plan: existing),
                if (state.sync.state == FixtureSyncState.failed) ...<Widget>[
                  const SizedBox(height: FxSpace.sm),
                  FxButton(
                    label: s.t('fixture.sync.retry'),
                    icon: Icons.refresh,
                    kind: FxButtonKind.secondary,
                    onPressed: controller.retrySync,
                  ),
                ],
              ],
              if (state.plan != null) ...<Widget>[
                const SizedBox(height: FxSpace.md),
                FxBadge(
                  label: s.t('fixture.dashboard.resumeDraft'),
                  tone: FxBadgeTone.info,
                  icon: Icons.edit_note,
                ),
              ],
              const SizedBox(height: FxSpace.lg),
              if (existing != null) ...<Widget>[
                FxButton(
                  label: s.t('fixture.dashboard.view'),
                  icon: Icons.visibility_outlined,
                  onPressed: () => context.push(FixturePaths.view(tournamentId)),
                ),
                const SizedBox(height: FxSpace.sm),
              ],
              FxButton(
                label: existing == null
                    ? s.t('fixture.dashboard.generate')
                    : s.t('fixture.dashboard.regenerate'),
                icon: Icons.auto_awesome,
                kind: existing == null ? FxButtonKind.primary : FxButtonKind.secondary,
                onPressed: () => context.push(FixturePaths.generate(tournamentId)),
              ),
            ],
          ),
        );
      },
    );
  }
}
