import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/navigation/screens.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/tournament/tournament.dart';
import '../../../core/tournament/tournament_enums.dart';
import '../../../core/tournament/tournament_repository.dart';
import '../../../core/widgets/app_badge.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/home_button_if_root.dart';
import '../../../core/widgets/neon_button.dart';
import '../../../core/widgets/stadium_background.dart';
import '../../tournament/presentation/tournament_summary.dart';

/// The tournaments the signed-in person made (Step 1.3), newest first.
class MyTournamentsPage extends ConsumerWidget {
  const MyTournamentsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final tournaments = ref.watch(myTournamentsProvider);
    final title = Screens.byId('mine.tournaments')?.titleFor(s.language) ?? s.tabMySports;

    return Scaffold(
      appBar: AppBar(title: Text(title), leading: homeButtonIfRoot(context)),
      body: StadiumBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenH,
              AppSpacing.md,
              AppSpacing.screenH,
              AppSpacing.xl,
            ),
            children: <Widget>[
              if (tournaments.isEmpty)
                EmptyStateCard(
                  icon: Icons.emoji_events_outlined,
                  message: '${s.tmEmptyTitle}\n${s.tmEmptyBody}',
                ),
              for (final Tournament tournament in tournaments) ...<Widget>[
                _TournamentCard(tournament: tournament),
                const SizedBox(height: AppSpacing.sm + 2),
              ],
              const SizedBox(height: AppSpacing.md),
              NeonButton(
                label: s.actionCreateTournament,
                icon: Icons.add,
                onPressed: () => context.push(AppRoutes.createTournament),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TournamentCard extends ConsumerWidget {
  const _TournamentCard({required this.tournament});

  final Tournament tournament;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final AppPalette p = context.palette;
    final AppText t = context.appText;
    final poster = ref
        .watch(tournamentRepositoryProvider)
        .photo(tournament.id, TournamentPhotoKind.poster);

    return GlassCard(
      onTap: () => context.push(AppRoutes.tournamentPath(tournament.id)),
      child: Row(
        children: <Widget>[
          ClipRRect(
            borderRadius: AppRadius.mdAll,
            child: SizedBox(
              width: 72,
              height: 72,
              child: poster == null
                  ? ColoredBox(
                      color: p.surfaceRaised,
                      child: Icon(
                        tournament.isCricket ? Icons.sports_cricket : Icons.sports_soccer,
                        color: p.accent,
                        size: 32,
                      ),
                    )
                  : Image.memory(poster, fit: BoxFit.cover, gaplessPlayback: true),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  tournament.name,
                  style: t.heading,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  s.formats.dateRange(tournament.startDate, tournament.endDate),
                  style: t.caption,
                ),
                const SizedBox(height: AppSpacing.xs + 2),
                AppBadge(
                  label: s.tnStatus(tournament.status),
                  tone: statusTone(tournament.status),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: p.textSecondary),
        ],
      ),
    );
  }
}
