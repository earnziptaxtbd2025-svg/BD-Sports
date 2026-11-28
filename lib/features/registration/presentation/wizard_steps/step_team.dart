import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/team/registration_draft_store.dart';
import '../../../../core/team/registration_providers.dart';
import '../../../../core/team/team_models.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../../../core/widgets/team_image.dart';
import '../../../team/presentation/team_form.dart';

/// Step 2: choose a saved team or a new one, then the team details.
class StepTeam extends ConsumerWidget {
  const StepTeam({
    super.key,
    required this.tournamentId,
    required this.sport,
    required this.showErrors,
  });

  final String tournamentId;
  final TeamSport sport;
  final bool showErrors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final t = context.appText;
    final s = context.s;
    final draft = ref.watch(registrationDraftProvider(tournamentId));
    final notifier = ref.read(registrationDraftProvider(tournamentId).notifier);
    final teams = [
      for (final b in ref.watch(myTeamsProvider).valueOrNull ?? const <TeamBundle>[])
        if (b.team.sport == sport) b,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.trChooseTeam, style: t.title.copyWith(color: p.textPrimary)),
        const SizedBox(height: AppSpacing.sm),
        for (final b in teams)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: GlassCard(
              borderColor: !draft.isNewTeam && draft.teamId == b.team.id ? p.accent : null,
              onTap: () => notifier.chooseTeam(b),
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  TeamImage(
                    name: b.team.name,
                    imageKey: TeamImageKeys.logo(b.team.id),
                    path: b.team.logoPath,
                    size: 40,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(b.team.name, style: t.body.copyWith(color: p.textPrimary)),
                  ),
                ],
              ),
            ),
          ),
        GlassCard(
          borderColor: draft.isNewTeam ? p.accent : null,
          onTap: notifier.startNewTeam,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Icon(Icons.add_circle_outline, color: p.accent),
              const SizedBox(width: AppSpacing.md),
              Text(s.trNewTeam, style: t.body.copyWith(color: p.textPrimary)),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        TeamForm(
          key: ValueKey(draft.teamId),
          teamId: draft.teamId,
          showErrors: showErrors,
          initial: TeamFormData(
            name: draft.teamName,
            description: draft.description,
            area: draft.area,
            phone: draft.contactPhone,
            logo: draft.logo,
            existingLogoPath: draft.logoPath,
          ),
          onChanged: (v) => notifier.setTeamFields(
            name: v.name,
            description: v.description,
            area: v.area,
            phone: v.phone,
            logo: v.logo,
          ),
        ),
      ],
    );
  }
}
