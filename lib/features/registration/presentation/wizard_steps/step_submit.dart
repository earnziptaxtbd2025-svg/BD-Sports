import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/team/registration_models.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/glass_card.dart';
import '../../../../core/widgets/neon_button.dart';

/// Step 5: the big submit button, then the success card.
class StepSubmit extends StatelessWidget {
  const StepSubmit({
    super.key,
    required this.submitting,
    required this.onSubmit,
    required this.result,
    required this.online,
  });

  final bool submitting;
  final VoidCallback onSubmit;
  final SubmitResult? result;
  final bool online;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = context.appText;
    final s = context.s;
    final r = result;
    if (r == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.trSubmitNote, style: t.body.copyWith(color: p.textSecondary)),
          const SizedBox(height: AppSpacing.lg),
          NeonButton(
            label: s.trSubmit,
            icon: Icons.send_outlined,
            expand: true,
            isLoading: submitting,
            onPressed: onSubmit,
          ),
        ],
      );
    }
    final waiting = r.registration.status == RegistrationStatus.waitlisted;
    final offline = r.queued && !online;
    return GlassCard(
      borderColor: p.accent,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            offline ? Icons.cloud_upload_outlined : Icons.check_circle_outline,
            size: 48,
            color: p.accent,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            offline ? s.trSubmittedOffline : s.trSubmitted,
            textAlign: TextAlign.center,
            style: t.heading.copyWith(color: p.textPrimary),
          ),
          if (waiting)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                s.trFullWaitlist,
                textAlign: TextAlign.center,
                style: t.body.copyWith(color: p.orangeText),
              ),
            ),
          const SizedBox(height: AppSpacing.lg),
          NeonButton(
            label: s.trOpenMyRegistrations,
            style: NeonButtonStyle.outline,
            expand: true,
            onPressed: () => context.go(AppRoutes.myRegistrations),
          ),
        ],
      ),
    );
  }
}
