import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../application/fixture_providers.dart';
import '../../domain/fixture_enums.dart';
import '../../engine/fixture_rules.dart' show FixtureRules, FixtureIssue;
import '../../routes/fixture_route_paths.dart';
import '../fixture_ui_kit.dart';
import '../l10n/fixture_strings.dart';
import '../widgets/config_panel.dart';
import 'fixture_gate.dart';

/// Screen C. Screen ID: tournament.fixture.configure
class FixtureConfigureScreen extends ConsumerWidget {
  const FixtureConfigureScreen({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = FixtureStrings.of(context);
    return FixtureGate(
      tournamentId: tournamentId,
      title: s.t('fixture.config.title'),
      fallbackPath: FixturePaths.generate(tournamentId),
      body: (context, state, controller) {
        final config = state.config;
        if (config == null) {
          return FxStateView(
            icon: Icons.tune,
            title: s.t('fixture.select.needFormat'),
            actionLabel: s.t('fixture.back'),
            onAction: () => context.go(FixturePaths.generate(tournamentId)),
          );
        }
        final issues = FixtureRules.checkConfiguration(config, state.selectedCount);
        final expected = issues.isEmpty
            ? FixtureRules.expectedMatchCount(
                format: config.format,
                teamCount: state.selectedCount,
                roundRobin: config.roundRobin,
                groupCount: config.groupCount,
                qualifiersPerGroup: config.qualifiersPerGroup,
              )
            : 0;
        return ListView(
          padding: const EdgeInsets.all(FxSpace.lg),
          children: <Widget>[
            FxCard(
              child: Row(
                children: <Widget>[
                  const Icon(Icons.account_tree_outlined),
                  const SizedBox(width: FxSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(s.formatName(config.format),
                            style: Theme.of(context).textTheme.titleSmall),
                        Text(
                          s.t('fixture.config.summary', {
                            'teams': state.selectedCount,
                            'matches': expected,
                          }),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: FxSpace.md),
            FxIssueBanner(messages: s.issues(<FixtureIssue>[...issues, ...state.issues])),
            ConfigPanel(
              config: config,
              teamCount: state.selectedCount,
              onChanged: controller.updateConfig,
              onMethodChanged: controller.setMethod,
            ),
          ],
        );
      },
      bottom: (context, state, controller) {
        final config = state.config;
        final blocked = config == null ||
            FixtureRules.checkConfiguration(config, state.selectedCount).isNotEmpty;
        return FxButton(
          key: const ValueKey<String>('configure-preview'),
          label: s.t('fixture.config.preview'),
          icon: Icons.preview_outlined,
          onPressed: blocked
              ? null
              : () {
                  controller.ensureArrangement();
                  controller.regenerate();
                  final next = ref.read(fixtureWizardProvider(tournamentId));
                  if (next.plan == null) return; // issues are shown on screen
                  if (next.arrangement == ArrangementMethod.manual) {
                    context.push(FixturePaths.arrange(tournamentId));
                  } else {
                    context.push(FixturePaths.preview(tournamentId));
                  }
                },
        );
      },
    );
  }
}
