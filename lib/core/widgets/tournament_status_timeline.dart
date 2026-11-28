import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../tournament/tournament_status.dart';
import 'glass_card.dart';
import 'neon_stepper.dart';
import 'tournament_status_badge.dart';

/// Step bar of the life cycle, or a red banner when cancelled.
class TournamentStatusTimeline extends StatelessWidget {
  const TournamentStatusTimeline({super.key, required this.status});

  final TournamentStatus status;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    if (status == TournamentStatus.cancelled) {
      final p = context.palette;
      return Semantics(
        container: true,
        label: s.tsCancelledBanner,
        child: GlassCard(
          borderColor: p.danger,
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Icon(Icons.cancel_outlined, color: p.danger),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  s.tsCancelledBanner,
                  style: context.appText.body.copyWith(color: p.textPrimary),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Semantics(
      container: true,
      label: tournamentStatusLabel(s, status),
      child: NeonStepper(
        labels: [
          s.tsDraft,
          s.tsPendingApproval,
          s.tsPublished,
          s.tsRegistrationStep,
          s.tsOngoing,
          s.tsCompleted,
        ],
        currentStep: status.timelineIndex,
      ),
    );
  }
}
