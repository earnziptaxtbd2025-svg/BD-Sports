import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/team/registration_draft_store.dart';
import '../../../../core/team/registration_models.dart';
import '../../../../core/team/team_models.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../../../core/widgets/player_tile.dart';
import '../../../../core/widgets/rule_issue_text.dart';
import '../../../../core/widgets/team_image.dart';
import '../../../../core/team/team_image_store.dart';

/// Step 4: summary of team, players and fee.
class StepReview extends ConsumerWidget {
  const StepReview({super.key, required this.info});

  final RegistrationTournamentInfo info;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final t = context.appText;
    final s = context.s;
    final d = ref.watch(registrationDraftProvider(info.id));
    final images = ref.watch(teamImageStoreProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.trReviewTitle, style: t.heading.copyWith(color: p.textPrimary)),
        const SizedBox(height: AppSpacing.md),
        GlassCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              TeamImage(
                name: d.teamName,
                imageKey: TeamImageKeys.logo(d.teamId),
                path: d.logoPath,
                size: 56,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.teamName, style: t.heading.copyWith(color: p.textPrimary)),
                    if (areaSummaryText(context, d.area).isNotEmpty)
                      Text(
                        areaSummaryText(context, d.area),
                        style: t.caption.copyWith(color: p.textSecondary),
                      ),
                    Text(d.contactPhone, style: t.caption.copyWith(color: p.textMuted)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        GlassCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.trPlayersCount(
                  d.players.length,
                  info.minPlayersOrDefault,
                  info.maxPlayersOrDefault,
                ),
                style: t.title.copyWith(color: p.textPrimary),
              ),
              for (final pl in d.players)
                PlayerTile(
                  name: pl.fullName,
                  jerseyNumber: pl.jerseyNumber,
                  position: pl.position,
                  isCaptain: pl.isCaptain,
                  photo: d.playerPhotos[pl.id] ?? images.get(TeamImageKeys.player(pl.id)),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Icon(
              d.accepted ? Icons.check_circle_outline : Icons.error_outline,
              color: d.accepted ? p.accent : p.danger,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(s.trAcceptRules, style: t.caption.copyWith(color: p.textSecondary)),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        GlassCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.trFeeTitle, style: t.title.copyWith(color: p.textPrimary)),
              const SizedBox(height: AppSpacing.xs),
              Text(
                info.feeTaka == 0 ? s.trFeeFree : s.trFeeTaka(info.feeTaka),
                style: t.heading.copyWith(color: p.textPrimary),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(s.trFeeNote, style: t.caption.copyWith(color: p.textMuted)),
            ],
          ),
        ),
      ],
    );
  }
}
