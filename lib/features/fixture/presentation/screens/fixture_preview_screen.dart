import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../application/fixture_providers.dart';
import '../../routes/fixture_route_paths.dart';
import '../fixture_ui_kit.dart';
import '../l10n/fixture_strings.dart';
import '../widgets/fixture_dialogs.dart';
import '../widgets/plan_scroll_view.dart';
import '../widgets/plan_views.dart';
import 'fixture_gate.dart';

/// Screen E. Screen ID: tournament.fixture.preview
class FixturePreviewScreen extends ConsumerWidget {
  const FixturePreviewScreen({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = FixtureStrings.of(context);
    final controller = ref.read(fixtureWizardProvider(tournamentId).notifier);

    Future<void> confirm() async {
      final st = ref.read(fixtureWizardProvider(tournamentId));
      final plan = st.plan;
      if (plan == null || st.busy) return;
      final ok = await showConfirmFixtureDialog(
        context,
        teams: plan.fixture.totalTeams,
        matches: plan.fixture.totalMatches,
      );
      if (!ok || !context.mounted) return;
      var replace = false;
      final existing = st.existing;
      if (existing != null) {
        replace = await showReplaceFixtureDialog(context, version: existing.fixture.version);
        if (!replace || !context.mounted) return;
      }
      final done = await controller.confirm(replace: replace);
      if (!context.mounted) return;
      if (done) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(s.t('fixture.preview.confirmed'))));
        context.go(FixturePaths.view(tournamentId));
      }
    }

    return FixtureGate(
      tournamentId: tournamentId,
      title: s.t('fixture.preview.title'),
      fallbackPath: FixturePaths.dashboard(tournamentId),
      body: (context, state, c) {
        final plan = state.plan;
        if (plan == null) {
          return ListView(
            padding: const EdgeInsets.all(FxSpace.lg),
            children: <Widget>[
              FxIssueBanner(messages: s.issues(state.issues)),
              FxStateView(
                icon: Icons.account_tree_outlined,
                title: s.t('fixture.preview.noPlan'),
                actionLabel: s.t('fixture.preview.regenerate'),
                onAction: c.regenerate,
              ),
            ],
          );
        }
        return PlanScrollView(
          plan: plan,
          header: <Widget>[
            FxBadge(
              label: s.t('fixture.preview.notSaved'),
              tone: FxBadgeTone.warning,
              icon: Icons.info_outline,
            ),
            const SizedBox(height: FxSpace.md),
            FxIssueBanner(messages: s.issues(state.issues)),
            SummaryCard(plan: plan),
            const SizedBox(height: FxSpace.md),
            Wrap(
              spacing: FxSpace.sm,
              runSpacing: FxSpace.sm,
              children: <Widget>[
                FxButton(
                  key: const ValueKey<String>('preview-shuffle'),
                  label: s.t('fixture.preview.shuffle'),
                  icon: Icons.shuffle,
                  kind: FxButtonKind.secondary,
                  expand: false,
                  onPressed: c.shuffle,
                ),
                FxButton(
                  key: const ValueKey<String>('preview-edit'),
                  label: s.t('fixture.preview.editArrangement'),
                  icon: Icons.edit_outlined,
                  kind: FxButtonKind.secondary,
                  expand: false,
                  onPressed: () =>
                      context.push(FixturePaths.arrange(tournamentId, fromPreview: true)),
                ),
                FxButton(
                  key: const ValueKey<String>('preview-regenerate'),
                  label: s.t('fixture.preview.regenerate'),
                  icon: Icons.refresh,
                  kind: FxButtonKind.secondary,
                  expand: false,
                  onPressed: c.regenerate,
                ),
                FxButton(
                  key: const ValueKey<String>('preview-reset'),
                  label: s.t('fixture.preview.resetArrangement'),
                  icon: Icons.restart_alt,
                  kind: FxButtonKind.secondary,
                  expand: false,
                  onPressed: c.resetArrangement,
                ),
              ],
            ),
          ],
        );
      },
      bottom: (context, state, c) => Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          FxButton(
            key: const ValueKey<String>('preview-save-draft'),
            label: s.t('fixture.preview.saveDraft'),
            icon: Icons.save_outlined,
            kind: FxButtonKind.secondary,
            onPressed: state.plan == null || state.busy
                ? null
                : () async {
                    await c.saveDraft();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(s.t('fixture.preview.draftSaved'))));
                  },
          ),
          const SizedBox(height: FxSpace.sm),
          FxButton(
            key: const ValueKey<String>('preview-confirm'),
            label: s.t('fixture.preview.confirm'),
            icon: Icons.check_circle_outline,
            busy: state.busy,
            onPressed: state.plan == null ? null : confirm,
          ),
        ],
      ),
    );
  }
}
