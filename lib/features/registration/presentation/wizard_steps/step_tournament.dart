import 'package:flutter/material.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/team/registration_models.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../../../core/widgets/tournament_status_badge.dart';
import '../../../tournament_format.dart';

/// Step 1: read-only tournament card and the agreement checkbox.
class StepTournament extends StatelessWidget {
  const StepTournament({
    super.key,
    required this.info,
    required this.approved,
    required this.accepted,
    required this.onAccepted,
  });

  final RegistrationTournamentInfo info;
  final int approved;
  final bool accepted;
  final ValueChanged<bool> onAccepted;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = context.appText;
    final s = context.s;
    Widget row(String label, String value) => Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: Text(label, style: t.caption.copyWith(color: p.textMuted)),
              ),
              Expanded(
                flex: 3,
                child: Text(value, style: t.body.copyWith(color: p.textPrimary)),
              ),
            ],
          ),
        );
    final limit = info.teamLimit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(info.title, style: t.heading.copyWith(color: p.textPrimary)),
              const SizedBox(height: AppSpacing.sm),
              TournamentStatusBadge(status: info.status),
              row(s.trSport, info.sport.name == 'football' ? s.trFootball : s.trCricket),
              if (info.startDate != null)
                row(s.trTournamentDates, dateRangeText(context, info.startDate, info.endDate)),
              if (info.areaSummary != null) row(s.trTournamentLocation, info.areaSummary!),
              row(s.trFeeTitle, info.feeTaka == 0 ? s.trFeeFree : s.trFeeTaka(info.feeTaka)),
              if (limit != null) ...[
                row(
                  s.trTeamLimit,
                  '$limit · ${s.trPlacesLeft(limit - approved < 0 ? 0 : limit - approved)}',
                ),
              ],
              if (info.registrationDeadline != null)
                row(s.trDeadline, dateRangeText(context, info.registrationDeadline, null)),
              row(
                s.trStepPlayers,
                s.trPlayersRange(info.minPlayersOrDefault, info.maxPlayersOrDefault),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: p.accent,
          value: accepted,
          onChanged: (v) => onAccepted(v ?? false),
          title: Text(s.trAcceptRules, style: t.body.copyWith(color: p.textPrimary)),
        ),
        if (limit != null && approved >= limit)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(s.trFullWaitlist, style: t.body.copyWith(color: p.orangeText)),
          ),
      ],
    );
  }
}
