import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../application/fixture_providers.dart';
import '../../routes/fixture_route_paths.dart';
import '../fixture_ui_kit.dart';
import '../l10n/fixture_strings.dart';
import '../widgets/arrangement_view.dart';
import 'fixture_gate.dart';

/// Screen D. Screen ID: tournament.fixture.arrange
class FixtureArrangeScreen extends ConsumerWidget {
  const FixtureArrangeScreen({
    super.key,
    required this.tournamentId,
    this.fromPreview = false,
  });

  final String tournamentId;
  final bool fromPreview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = FixtureStrings.of(context);
    return FixtureGate(
      tournamentId: tournamentId,
      title: s.t('fixture.arrange.title'),
      fallbackPath: FixturePaths.generate(tournamentId),
      body: (context, state, controller) {
        if (state.history == null) {
          // Build the arrangement once data is loaded; idempotent, no loop.
          WidgetsBinding.instance.addPostFrameCallback((_) => controller.ensureArrangement());
        }
        final format = state.format;
        final value = state.arrangementValue;
        if (format == null || value == null) {
          return FxStateView(
            icon: Icons.tune,
            title: s.t('fixture.select.needFormat'),
            actionLabel: s.t('fixture.back'),
            onAction: () => context.go(FixturePaths.generate(tournamentId)),
          );
        }
        final history = state.history!;
        return ListView(
          padding: const EdgeInsets.all(FxSpace.lg),
          children: <Widget>[
            Text(s.t('fixture.arrange.hint')),
            const SizedBox(height: FxSpace.md),
            FxIssueBanner(messages: s.issues(state.issues)),
            Wrap(
              spacing: FxSpace.sm,
              runSpacing: FxSpace.sm,
              children: <Widget>[
                FxButton(
                  key: const ValueKey<String>('arrange-undo'),
                  label: s.t('fixture.arrange.undo'),
                  icon: Icons.undo,
                  kind: FxButtonKind.secondary,
                  expand: false,
                  onPressed: history.canUndo ? controller.undo : null,
                ),
                FxButton(
                  key: const ValueKey<String>('arrange-reset'),
                  label: s.t('fixture.arrange.reset'),
                  icon: Icons.restart_alt,
                  kind: FxButtonKind.secondary,
                  expand: false,
                  onPressed: history.canUndo ? controller.resetArrangement : null,
                ),
                FxButton(
                  key: const ValueKey<String>('arrange-shuffle'),
                  label: s.t('fixture.arrange.shuffle'),
                  icon: Icons.shuffle,
                  kind: FxButtonKind.secondary,
                  expand: false,
                  onPressed: controller.shuffle,
                ),
              ],
            ),
            const SizedBox(height: FxSpace.lg),
            ArrangementView(
              format: format,
              order: value.order,
              groups: format.hasGroups ? controller.currentGroups() : const <List<String>>[],
              onMove: controller.move,
              onSwap: controller.swap,
              onMoveToGroup: controller.moveToGroup,
            ),
          ],
        );
      },
      bottom: (context, state, controller) => FxButton(
        key: const ValueKey<String>('arrange-done'),
        label: s.t('fixture.config.preview'),
        icon: Icons.preview_outlined,
        onPressed: () {
          controller.regenerate();
          final next = ref.read(fixtureWizardProvider(tournamentId));
          if (next.plan == null) return;
          if (fromPreview && context.canPop()) {
            context.pop();
          } else {
            context.push(FixturePaths.preview(tournamentId));
          }
        },
      ),
    );
  }
}
