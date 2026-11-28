import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../application/fixture_providers.dart';
import '../../data/fixture_data_models.dart';
import '../../domain/fixture.dart';
import '../../domain/fixture_enums.dart';
import '../../routes/fixture_route_paths.dart';
import '../fixture_ui_kit.dart';
import '../l10n/fixture_strings.dart';
import '../widgets/plan_scroll_view.dart';
import '../widgets/plan_views.dart';
import 'fixture_gate.dart';

/// Screen F: saved fixture and its versions. Screen ID: tournament.fixture.view
class FixtureViewScreen extends ConsumerWidget {
  const FixtureViewScreen({super.key, required this.tournamentId, this.version});

  final String tournamentId;
  final int? version;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = FixtureStrings.of(context);
    return FixtureGate(
      tournamentId: tournamentId,
      title: s.t('fixture.view.title'),
      fallbackPath: FixturePaths.dashboard(tournamentId),
      body: (context, state, controller) {
        final versions = ref.watch(fixtureVersionsProvider(tournamentId)).valueOrNull ??
            <FixturePlan>[if (state.existing != null) state.existing!];
        FixturePlan? shown;
        if (version != null) {
          for (final p in versions) {
            if (p.fixture.version == version) shown = p;
          }
        }
        shown ??= state.existing ?? (versions.isEmpty ? null : versions.first);
        if (shown == null) {
          return FxStateView(
            icon: Icons.account_tree_outlined,
            title: s.t('fixture.view.empty'),
            actionLabel: s.t('fixture.dashboard.generate'),
            onAction: () => context.push(FixturePaths.generate(tournamentId)),
          );
        }
        final plan = shown;
        final isCurrent = plan.fixture.status == FixtureStatus.confirmed;
        return PlanScrollView(
          plan: plan,
          header: <Widget>[
            Wrap(
              spacing: FxSpace.sm,
              runSpacing: FxSpace.sm,
              children: <Widget>[
                FxBadge(
                  label: s.t('fixture.dashboard.version', {'n': plan.fixture.version}),
                  tone: isCurrent ? FxBadgeTone.success : FxBadgeTone.neutral,
                ),
                FxBadge(label: s.statusName(plan.fixture.status)),
                if (isCurrent) SyncChip(info: state.sync),
              ],
            ),
            if (isCurrent && state.sync.state == FixtureSyncState.failed)
              Padding(
                padding: const EdgeInsets.only(top: FxSpace.sm),
                child: FxButton(
                  label: s.t('fixture.sync.retry'),
                  icon: Icons.refresh,
                  kind: FxButtonKind.secondary,
                  onPressed: controller.retrySync,
                ),
              ),
            if (isCurrent && state.sync.state == FixtureSyncState.pending)
              Padding(
                padding: const EdgeInsets.only(top: FxSpace.sm),
                child: Text(s.t('fixture.sync.offlineNote'),
                    style: Theme.of(context).textTheme.bodySmall),
              ),
            const SizedBox(height: FxSpace.md),
            SummaryCard(plan: plan),
          ],
          footer: <Widget>[
            if (versions.length > 1) ...<Widget>[
              FxSectionTitle(s.t('fixture.view.versions')),
              for (final p in versions)
                Padding(
                  padding: const EdgeInsets.only(bottom: FxSpace.sm),
                  child: FxCard(
                    key: ValueKey<String>('version-${p.fixture.version}'),
                    selected: p.fixture.id == plan.fixture.id,
                    onTap: () => context.go(
                      FixturePaths.view(tournamentId, version: p.fixture.version),
                    ),
                    semanticsLabel: s.t('fixture.view.versionItem', {
                      'n': p.fixture.version,
                      'status': s.statusName(p.fixture.status),
                    }),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(s.t('fixture.view.versionItem', {
                            'n': p.fixture.version,
                            'status': s.statusName(p.fixture.status),
                          })),
                        ),
                        if (p.fixture.status == FixtureStatus.confirmed)
                          FxBadge(
                            label: s.t('fixture.view.current'),
                            tone: FxBadgeTone.success,
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}
