import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_formats.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/neon_button.dart';
import '../../../core/widgets/stadium_background.dart';
import '../../matches/presentation/providers/match_providers.dart';
import '../application/standings_providers.dart';
import '../domain/standings_models.dart';

/// Football points table of one tournament (Step 1.10): matches, wins, draws, losses,
/// goals for and against, goal difference, points and win percentage.
class PointsTablePage extends ConsumerWidget {
  const PointsTablePage({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final outcome = ref.watch(standingsProvider(tournamentId));

    Future<void> refresh() async {
      ref.invalidate(matchesForTournamentProvider(tournamentId));
      ref.invalidate(standingsProvider(tournamentId));
      try {
        await ref.read(standingsProvider(tournamentId).future);
      } on Object {
        // The error state below shows the problem.
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(s.ptTitle)),
      body: StadiumBackground(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenH,
                AppSpacing.md,
                AppSpacing.screenH,
                AppSpacing.xl,
              ),
              children: <Widget>[
                outcome.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, __) => Column(
                    children: <Widget>[
                      EmptyStateCard(
                        icon: Icons.cloud_off_outlined,
                        message: s.ptLoadError,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      NeonButton(
                        label: s.srRetry,
                        icon: Icons.refresh,
                        onPressed: refresh,
                      ),
                    ],
                  ),
                  data: (value) => _Content(outcome: value),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.outcome});

  final StandingsOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    switch (outcome.availability) {
      case StandingsAvailability.tournamentNotFound:
        return EmptyStateCard(
          icon: Icons.search_off_outlined,
          message: s.ptNotFound,
        );
      case StandingsAvailability.notFootball:
        return EmptyStateCard(
          icon: Icons.sports_cricket_outlined,
          message: s.ptNotFootball,
        );
      case StandingsAvailability.formatWithoutTable:
        return EmptyStateCard(
          icon: Icons.account_tree_outlined,
          message: s.ptFormatNoTable,
        );
      case StandingsAvailability.ready:
        break;
    }

    final StandingsResult result = outcome.result!;
    final AppPalette p = context.palette;
    final AppText t = context.appText;

    if (!result.hasTeams) {
      return EmptyStateCard(
        icon: Icons.groups_outlined,
        message: '${s.ptNoTeamsTitle}\n${s.ptNoTeamsBody}',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (outcome.fromCache) ...<Widget>[
          _Note(icon: Icons.offline_pin_outlined, text: s.ptFromCache),
          const SizedBox(height: AppSpacing.sm),
        ],
        for (final StandingsTable table in result.tables) ...<Widget>[
          if (table.groupName != null || result.tables.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(
                table.groupName ?? s.ptNoGroup,
                style: t.heading,
              ),
            ),
          _TableCard(table: table),
          const SizedBox(height: AppSpacing.md),
        ],
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(s.ptRulesNote, style: t.caption),
              if (result.hasTies) ...<Widget>[
                const SizedBox(height: AppSpacing.sm),
                Text(s.ptTiedNote, style: t.caption),
              ],
              const SizedBox(height: AppSpacing.sm),
              Text(
                s.ptMatchesCounted(result.countedMatches),
                style: t.caption.copyWith(color: p.textMuted),
              ),
              if (result.problemCount > 0) ...<Widget>[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  s.ptSkippedNote(result.problemCount),
                  style: t.caption.copyWith(color: p.orangeText),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = context.palette;
    final AppText t = context.appText;
    return Row(
      children: <Widget>[
        Icon(icon, size: 16, color: p.textMuted),
        const SizedBox(width: AppSpacing.xs),
        Expanded(child: Text(text, style: t.caption)),
      ],
    );
  }
}

/// The columns, left to right. Widths are fixed so the header and rows line up.
const double _posW = 34;
const double _teamW = 150;
const double _numW = 40;
const double _ptsW = 48;
const double _winW = 62;

class _TableCard extends StatelessWidget {
  const _TableCard({required this.table});

  final StandingsTable table;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final AppPalette p = context.palette;
    final AppText t = context.appText;
    final AppFormats f = AppFormats(s.language);

    Widget cell(String text, double width,
        {TextStyle? style, Alignment align = Alignment.center}) {
      return SizedBox(
        width: width,
        child: Align(
          alignment: align,
          child: Text(
            text,
            style: style ?? t.body,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }

    final TextStyle head = t.caption.copyWith(
      color: p.textMuted,
      fontWeight: FontWeight.w700,
    );
    final TextStyle numStyle = AppTextStyles.tableNumber.copyWith(color: p.textPrimary);

    String signed(int value) => f.digits(value > 0 ? '+$value' : '$value');

    return GlassCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                cell(s.ptColPos, _posW, style: head),
                cell(s.ptColTeam, _teamW, style: head, align: Alignment.centerLeft),
                cell(s.ptColMp, _numW, style: head),
                cell(s.ptColW, _numW, style: head),
                cell(s.ptColD, _numW, style: head),
                cell(s.ptColL, _numW, style: head),
                cell(s.ptColGf, _numW, style: head),
                cell(s.ptColGa, _numW, style: head),
                cell(s.ptColGd, _numW + 6, style: head),
                cell(s.ptColPts, _ptsW, style: head),
                cell(s.ptColWin, _winW, style: head),
              ],
            ),
            Divider(height: AppSpacing.md, color: p.divider),
            if (table.rows.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Text(s.ptNoTeamsInGroup, style: t.caption),
              ),
            for (final StandingRow row in table.rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Semantics(
                  label: s.ptRowSemantics(
                    row.position,
                    row.teamName,
                    row.points,
                  ),
                  child: ExcludeSemantics(
                    child: Row(
                      children: <Widget>[
                        cell(
                          '${f.digits('${row.position}')}${row.tied ? '=' : ''}',
                          _posW,
                          style: numStyle.copyWith(
                            color: row.position == 1 ? p.accent : p.textSecondary,
                          ),
                        ),
                        cell(
                          row.teamName,
                          _teamW,
                          align: Alignment.centerLeft,
                          style: t.body.copyWith(fontWeight: FontWeight.w600),
                        ),
                        cell(f.number(row.mp), _numW, style: numStyle),
                        cell(f.number(row.w), _numW, style: numStyle),
                        cell(f.number(row.d), _numW, style: numStyle),
                        cell(f.number(row.l), _numW, style: numStyle),
                        cell(f.number(row.gf), _numW, style: numStyle),
                        cell(f.number(row.ga), _numW, style: numStyle),
                        cell(signed(row.gd), _numW + 6, style: numStyle),
                        cell(
                          f.number(row.points),
                          _ptsW,
                          style: numStyle.copyWith(
                            color: p.accent,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        cell(
                          f.digits(row.winPct.toStringAsFixed(1)),
                          _winW,
                          style: numStyle,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
