import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../domain/fixture_enums.dart';
import '../../engine/fixture_rules.dart' show FixtureRules, FixtureIssue;
import '../../routes/fixture_route_paths.dart';
import '../fixture_ui_kit.dart';
import '../l10n/fixture_strings.dart';
import '../widgets/format_widgets.dart';
import '../widgets/team_widgets.dart';
import 'fixture_gate.dart';

/// Screen B: team selection + format. Screen ID: tournament.fixture.generate
class FixtureGenerateScreen extends StatelessWidget {
  const FixtureGenerateScreen({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  Widget build(BuildContext context) {
    final s = FixtureStrings.of(context);
    return FixtureGate(
      tournamentId: tournamentId,
      title: s.t('fixture.select.title'),
      fallbackPath: FixturePaths.dashboard(tournamentId),
      body: (context, state, controller) {
        if (state.eligible.isEmpty) {
          return FxStateView(
            icon: Icons.groups_outlined,
            title: s.t('fixture.select.noApproved'),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(FxSpace.lg),
          children: <Widget>[
            Text(s.t('fixture.select.sameTeamNote'), style: Theme.of(context).textTheme.bodySmall),
            FxSectionTitle(
              s.t('fixture.select.teamsHeader'),
              trailing: FxBadge(
                label: s.t('fixture.select.selected', {'n': state.selectedCount}),
                tone: FxBadgeTone.info,
              ),
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: FxButton(
                    key: const ValueKey<String>('select-all'),
                    label: s.t('fixture.select.selectAll'),
                    kind: FxButtonKind.secondary,
                    onPressed: controller.selectAll,
                  ),
                ),
                const SizedBox(width: FxSpace.sm),
                Expanded(
                  child: FxButton(
                    key: const ValueKey<String>('select-clear'),
                    label: s.t('fixture.select.clear'),
                    kind: FxButtonKind.secondary,
                    onPressed: controller.clearSelection,
                  ),
                ),
              ],
            ),
            const SizedBox(height: FxSpace.md),
            TeamSelectionList(
              teams: state.eligible,
              selectedIds: state.selectedIds,
              onToggle: controller.toggleTeam,
            ),
            FxSectionTitle(s.t('fixture.select.formatHeader')),
            for (final f in FixtureFormat.values)
              Padding(
                padding: const EdgeInsets.only(bottom: FxSpace.sm),
                child: FormatCard(
                  format: f,
                  selected: state.format == f,
                  onTap: () => controller.setFormat(f),
                ),
              ),
            if (state.format != null)
              FxIssueBanner(
                messages: s.issues(
                  FixtureRules.checkConfiguration(state.config!, state.selectedCount),
                ),
              ),
          ],
        );
      },
      bottom: (context, state, controller) {
        final format = state.format;
        final issues = format == null || state.config == null
            ? const <FixtureIssue>[]
            : FixtureRules.checkConfiguration(state.config!, state.selectedCount);
        final canContinue = format != null && state.selectedCount > 0 && issues.isEmpty;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (format == null)
              Padding(
                padding: const EdgeInsets.only(bottom: FxSpace.sm),
                child: Text(s.t('fixture.select.needFormat'),
                    style: Theme.of(context).textTheme.bodySmall),
              ),
            FxButton(
              key: const ValueKey<String>('generate-continue'),
              label: s.t('fixture.select.continue'),
              icon: Icons.arrow_forward,
              onPressed: canContinue
                  ? () => context.push(FixturePaths.configure(tournamentId))
                  : null,
            ),
          ],
        );
      },
    );
  }
}
