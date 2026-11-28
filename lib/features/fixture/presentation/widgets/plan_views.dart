import 'package:flutter/material.dart';

import '../../data/fixture_data_models.dart';
import '../../domain/fixture.dart';
import '../../domain/fixture_enums.dart';
import '../../domain/fixture_models.dart';
import '../../engine/fixture_preview_builder.dart';
import '../fixture_ui_kit.dart';
import '../l10n/fixture_strings.dart';
import 'slot_labeler.dart';

class SummaryCard extends StatelessWidget {
  const SummaryCard({super.key, required this.plan, this.footer});

  final FixturePlan plan;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final s = FixtureStrings.of(context);
    final preview = FixturePreviewBuilder.build(plan);
    final theme = Theme.of(context);
    Widget stat(String label, int value) => Expanded(
          child: Semantics(
            container: true,
            label: '$label ${s.number(value)}',
            child: ExcludeSemantics(
              child: Column(
                children: <Widget>[
                  Text(s.number(value), style: theme.textTheme.headlineSmall),
                  Text(label, style: theme.textTheme.bodySmall, textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        );
    return FxCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(s.formatName(preview.format), style: theme.textTheme.titleMedium),
          const SizedBox(height: FxSpace.md),
          Row(
            children: <Widget>[
              stat(s.t('fixture.preview.teams'), preview.totalTeams),
              stat(s.t('fixture.preview.matches'), preview.totalMatches),
              stat(s.t('fixture.preview.rounds'), preview.totalRounds),
              if (preview.groupCount > 0) stat(s.t('fixture.preview.groups'), preview.groupCount),
            ],
          ),
          if (footer != null) ...<Widget>[const SizedBox(height: FxSpace.md), footer!],
        ],
      ),
    );
  }
}

class SyncChip extends StatelessWidget {
  const SyncChip({super.key, required this.info});

  final FixtureSyncInfo info;

  @override
  Widget build(BuildContext context) {
    final s = FixtureStrings.of(context);
    final (tone, icon) = switch (info.state) {
      FixtureSyncState.synced => (FxBadgeTone.success, Icons.cloud_done_outlined),
      FixtureSyncState.pending => (FxBadgeTone.warning, Icons.cloud_upload_outlined),
      FixtureSyncState.syncing => (FxBadgeTone.info, Icons.sync),
      FixtureSyncState.failed => (FxBadgeTone.danger, Icons.cloud_off_outlined),
    };
    return Semantics(
      label: s.syncName(info.state),
      child: FxBadge(label: s.syncName(info.state), tone: tone, icon: icon),
    );
  }
}

class MatchTile extends StatelessWidget {
  const MatchTile({super.key, required this.match, required this.labeler, this.width});

  final FixtureMatch match;
  final SlotLabeler labeler;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final s = labeler.strings;
    final theme = Theme.of(context);
    Widget side(String text, bool placeholder) => Text(
          text,
          style: placeholder
              ? theme.textTheme.bodyMedium?.copyWith(
                  fontStyle: FontStyle.italic, color: theme.colorScheme.onSurfaceVariant)
              : theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        );
    return SizedBox(
      width: width,
      child: Semantics(
        container: true,
        label: labeler.semantics(match),
        child: ExcludeSemantics(
          child: FxCard(
            key: ValueKey<String>('match-${match.matchNumber}'),
            padding: const EdgeInsets.all(FxSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(s.t('fixture.match.number', {'n': match.matchNumber}),
                    style: theme.textTheme.labelSmall),
                const SizedBox(height: FxSpace.xs),
                side(labeler.slotA(match), labeler.isPlaceholder(match.teamAId, match.teamASource)),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(s.t('fixture.match.vs'), style: theme.textTheme.labelSmall),
                ),
                side(labeler.slotB(match), labeler.isPlaceholder(match.teamBId, match.teamBSource)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Flattened rows for the lazy rounds list.
sealed class _Row {}

class _SectionRow extends _Row {
  _SectionRow(this.stage, this.count);
  final FixtureStage stage;
  final int count;
}

class _RoundRow extends _Row {
  _RoundRow(this.round);
  final FixtureRound round;
}

class _MatchRow extends _Row {
  _MatchRow(this.match);
  final FixtureMatch match;
}

/// Lazy list of all rounds and matches (a 64-team league has 2,000+ matches).
class RoundsSliver extends StatelessWidget {
  const RoundsSliver({super.key, required this.plan});

  final FixturePlan plan;

  @override
  Widget build(BuildContext context) {
    final s = FixtureStrings.of(context);
    final labeler = SlotLabeler(plan, s);
    final preview = FixturePreviewBuilder.build(plan);
    final rows = <_Row>[];
    for (final section in preview.sections) {
      rows.add(_SectionRow(section.stage, section.matchCount));
      for (final round in section.rounds) {
        rows.add(_RoundRow(round));
        for (final m in round.matches) {
          rows.add(_MatchRow(m));
        }
      }
    }
    return SliverList.builder(
      itemCount: rows.length,
      itemBuilder: (context, i) {
        final row = rows[i];
        switch (row) {
          case _SectionRow():
            return FxSectionTitle(s.stageName(row.stage));
          case _RoundRow():
            final byes = row.round.byeTeamIds.map(labeler.teamName).where((n) => n.isNotEmpty);
            return Padding(
              padding: const EdgeInsets.only(top: FxSpace.sm, bottom: FxSpace.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Semantics(
                    header: true,
                    child: Text(s.roundLabel(row.round),
                        style: Theme.of(context).textTheme.titleSmall),
                  ),
                  if (byes.isNotEmpty)
                    Text(s.t('fixture.round.bye', {'teams': byes.join(', ')}),
                        style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            );
          case _MatchRow():
            return Padding(
              padding: const EdgeInsets.only(bottom: FxSpace.sm),
              child: MatchTile(match: row.match, labeler: labeler),
            );
        }
      },
    );
  }
}

/// Horizontal bracket: one column per round. Used for knockout and double
/// elimination sections.
class BracketView extends StatelessWidget {
  const BracketView({super.key, required this.plan});

  final FixturePlan plan;

  @override
  Widget build(BuildContext context) {
    final s = FixtureStrings.of(context);
    final labeler = SlotLabeler(plan, s);
    final sections = FixturePreviewBuilder.build(plan)
        .sections
        .where((sec) => sec.stage != FixtureStage.group && sec.stage != FixtureStage.league)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final section in sections) ...<Widget>[
          FxSectionTitle(s.stageName(section.stage)),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final round in section.rounds)
                  Padding(
                    padding: const EdgeInsets.only(right: FxSpace.md),
                    child: SizedBox(
                      width: 200,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(s.roundLabel(round), style: Theme.of(context).textTheme.titleSmall),
                          const SizedBox(height: FxSpace.sm),
                          for (final m in round.matches)
                            Padding(
                              padding: const EdgeInsets.only(bottom: FxSpace.sm),
                              child: MatchTile(match: m, labeler: labeler),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class GroupsView extends StatelessWidget {
  const GroupsView({super.key, required this.plan});

  final FixturePlan plan;

  @override
  Widget build(BuildContext context) {
    final s = FixtureStrings.of(context);
    final labeler = SlotLabeler(plan, s);
    return Column(
      children: <Widget>[
        for (final g in plan.groups)
          Padding(
            padding: const EdgeInsets.only(bottom: FxSpace.sm),
            child: FxCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Semantics(
                    header: true,
                    child: Text(s.t('fixture.arrange.group', {'name': g.name}),
                        style: Theme.of(context).textTheme.titleSmall),
                  ),
                  const SizedBox(height: FxSpace.xs),
                  for (final id in g.teamIds)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(labeler.teamName(id)),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
