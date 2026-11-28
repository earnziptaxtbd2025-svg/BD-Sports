import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/current_user_provider.dart';
import '../../../core/config/env.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/public_links/short_id.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/tournament/tournament.dart';
import '../../../core/tournament/tournament_enums.dart';
import '../../../core/tournament/status_rules.dart';
import '../../../core/tournament/tournament_repository.dart';
import '../../../core/tournament/tournament_status_service.dart';
import '../../../core/widgets/home_button_if_root.dart';
import '../../../core/widgets/neon_button.dart';
import '../../../core/widgets/stadium_background.dart';
import '../../../core/widgets/state_view.dart';
import '../../safety/safety.dart'
    show ReportButton, ReportTargetType, ReviewSection;
import 'tournament_status_panel.dart';
import 'tournament_summary.dart';

/// The page of one tournament (`/t/:id`). Step 1.3 shows the details. Teams, fixtures
/// and the points table are added by the next steps.
///
/// A tournament that is not published yet is shown only to its organizer.
class TournamentDetailPage extends ConsumerWidget {
  const TournamentDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final user = ref.watch(currentUserProvider);
    final repository = ref.watch(tournamentRepositoryProvider);

    if (!ShortId.isValid(id)) {
      return Scaffold(
        appBar: AppBar(title: Text(s.linkTitle), leading: homeButtonIfRoot(context)),
        body: StateView(
          icon: Icons.link_off,
          title: s.linkInvalid,
          actionLabel: s.goHome,
          onAction: () => context.go(AppRoutes.home),
        ),
      );
    }

    // Rebuild when the status changes (Step 1.4).
    ref.watch(tournamentStatusProvider(id));
    final Tournament? tournament = repository.byId(id);
    final bool canManage = StatusRules.actorsFor(user, id, organizerId: tournament?.organizerId)
        .isNotEmpty;
    final bool visible = tournament != null &&
        (tournament.status.isPublic ||
            tournament.organizerId == user?.id ||
            canManage);

    if (!visible) {
      return Scaffold(
        appBar: AppBar(
          title: Text(s.tnNotFoundTitle),
          leading: homeButtonIfRoot(context),
        ),
        body: StateView(
          icon: Icons.search_off,
          title: s.tnNotFoundTitle,
          message: s.tnNotFoundBody,
          actionLabel: s.goHome,
          onAction: () => context.go(AppRoutes.home),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(tournament.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        leading: homeButtonIfRoot(context),
      ),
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
              TournamentSummaryView(
                tournament: tournament,
                poster: repository.photo(tournament.id, TournamentPhotoKind.poster),
                groundPhoto: repository.photo(tournament.id, TournamentPhotoKind.ground),
                prizePhoto: repository.photo(tournament.id, TournamentPhotoKind.prize),
              ),
              if (tournament.sport == TournamentSport.football &&
                  tournament.status.isPublic &&
                  tournament.format != TournamentFormat.knockout &&
                  tournament.format != TournamentFormat.doubleElimination) ...<Widget>[
                const SizedBox(height: AppSpacing.lg),
                NeonButton(
                  label: s.ptTitle,
                  icon: Icons.leaderboard_outlined,
                  style: NeonButtonStyle.outline,
                  onPressed: () =>
                      context.push(AppRoutes.pointsTablePath(tournament.id)),
                ),
              ],
              if (tournament.status.isPublic &&
                  (tournament.format == TournamentFormat.knockout ||
                      tournament.format == TournamentFormat.groupKnockout ||
                      tournament.format == TournamentFormat.doubleElimination)) ...<Widget>[
                const SizedBox(height: AppSpacing.lg),
                NeonButton(
                  label: s.kbTitle,
                  icon: Icons.account_tree_outlined,
                  style: NeonButtonStyle.outline,
                  onPressed: () =>
                      context.push(AppRoutes.bracketPath(tournament.id)),
                ),
                if (canManage) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  NeonButton(
                    label: s.kbManageTitle,
                    icon: Icons.tune,
                    style: NeonButtonStyle.outline,
                    onPressed: () =>
                        context.push(AppRoutes.bracketManagePath(tournament.id)),
                  ),
                ],
              ],
              if (canManage) ...<Widget>[
                const SizedBox(height: AppSpacing.lg),
                TournamentStatusPanel(tournamentId: tournament.id),
              ],
              // Step 1.15: reviews and reports use Supabase, so only with the backend.
              if (Env.isSupabaseConfigured && tournament.status.isPublic) ...<Widget>[
                const SizedBox(height: AppSpacing.lg),
                ReviewSection(tournamentId: tournament.id, isLoggedIn: user != null),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: ReportButton(
                    targetType: ReportTargetType.tournament,
                    targetId: tournament.id,
                    targetLabel: tournament.name,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
