import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/team/registration_providers.dart';
import '../../../core/team/team_image_store.dart';
import '../../../core/team/team_models.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/brand_app_bar.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/neon_button.dart';
import '../../../core/widgets/player_tile.dart';
import '../../../core/widgets/rule_issue_text.dart';
import '../../../core/widgets/team_image.dart';

/// Public team page. Never shows a phone number. Player photos only when the
/// team allowed them (the public data has no photo path otherwise).
class TeamDetailPage extends ConsumerWidget {
  const TeamDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final p = context.palette;
    final t = context.appText;
    final async = ref.watch(publicTeamProvider(id));
    final owner = ref.watch(teamBundleProvider(id)).valueOrNull != null;
    return Scaffold(
      backgroundColor: p.bgBase,
      appBar: BrandAppBar(title: s.trRegisteredTeams),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => _Message(text: s.trTeamNotFound),
        data: (view) {
          if (view == null) return _Message(text: s.trTeamNotFound);
          final images = ref.watch(teamImageStoreProvider);
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.screenH),
            children: [
              GlassCard(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  children: [
                    TeamImage(
                      name: view.name,
                      imageKey: TeamImageKeys.logo(view.teamId),
                      path: view.logoPath,
                      size: 88,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      view.name,
                      textAlign: TextAlign.center,
                      style: t.heading.copyWith(color: p.textPrimary),
                    ),
                    if (areaSummaryText(context, view.area).isNotEmpty)
                      Text(
                        areaSummaryText(context, view.area),
                        textAlign: TextAlign.center,
                        style: t.caption.copyWith(color: p.textSecondary),
                      ),
                    if (view.captainName != null)
                      Text(
                        s.trCaptainLabel(view.captainName!),
                        style: t.caption.copyWith(color: p.textSecondary),
                      ),
                    Text(
                      s.trPlayersLabel(view.playerCount),
                      style: t.caption.copyWith(color: p.textSecondary),
                    ),
                    if (owner) ...[
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          NeonButton(
                            label: s.trEditTeam,
                            icon: Icons.edit_outlined,
                            style: NeonButtonStyle.outline,
                            onPressed: () => context.push(AppRoutes.teamEditPath(view.teamId)),
                          ),
                          NeonButton(
                            label: s.trSquad,
                            icon: Icons.groups_outlined,
                            style: NeonButtonStyle.outline,
                            onPressed: () => context.push(AppRoutes.teamSquadPath(view.teamId)),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  _Stat(icon: Icons.groups_outlined, text: s.trPlayersLabel(view.playerCount)),
                  const SizedBox(width: AppSpacing.sm),
                  _Stat(
                    icon: Icons.workspace_premium_outlined,
                    text: view.captainName ?? '-',
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  _Stat(
                    icon: Icons.sports,
                    text: view.players.any((x) => const ['BAT', 'BOWL', 'ALL', 'WK'].contains(x.position))
                        ? s.trCricket
                        : s.trFootball,
                  ),
                ],
              ),
              if (view.description != null) ...[
                const SizedBox(height: AppSpacing.md),
                GlassCard(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.trAbout, style: t.title.copyWith(color: p.textPrimary)),
                      const SizedBox(height: AppSpacing.sm),
                      Text(view.description!, style: t.body.copyWith(color: p.textSecondary)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              GlassCard(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.trSquad, style: t.title.copyWith(color: p.textPrimary)),
                    for (final pl in view.players)
                      PlayerTile(
                        name: pl.fullName,
                        jerseyNumber: pl.jerseyNumber,
                        position: pl.position,
                        isCaptain: pl.isCaptain,
                        photo: pl.photoPath == null
                            ? null
                            : images.get(TeamImageKeys.player(pl.id)),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: EmptyStateCard(icon: Icons.groups_outlined, message: text),
      );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Expanded(
      child: GlassCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          children: [
            Icon(icon, color: p.accent),
            const SizedBox(height: AppSpacing.xs),
            Text(
              text,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.appText.caption.copyWith(color: p.textPrimary),
            ),
          ],
        ),
      ),
    );
  }
}
