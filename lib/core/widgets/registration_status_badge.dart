import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../team/registration_models.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'app_badge.dart';

/// Status of a registration. Shows the local sync state first.
class RegistrationStatusBadge extends StatelessWidget {
  const RegistrationStatusBadge({
    super.key,
    required this.status,
    this.syncState = RegistrationSyncState.synced,
    this.syncReason,
  });

  final RegistrationStatus status;
  final RegistrationSyncState syncState;
  final String? syncReason;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final AppBadge badge;
    if (syncState == RegistrationSyncState.sending) {
      badge = AppBadge(
        label: s.trStatusSending,
        tone: AppBadgeTone.info,
        icon: Icons.cloud_upload_outlined,
      );
    } else if (syncState == RegistrationSyncState.notAccepted) {
      badge = AppBadge(
        label: s.trStatusNotAccepted,
        tone: AppBadgeTone.danger,
        icon: Icons.error_outline,
      );
    } else {
      badge = switch (status) {
        RegistrationStatus.pending => AppBadge(
            label: s.trStatusPending,
            tone: AppBadgeTone.warning,
            icon: Icons.schedule,
          ),
        RegistrationStatus.approved => AppBadge(
            label: s.trStatusApproved,
            tone: AppBadgeTone.success,
            icon: Icons.check_circle_outline,
          ),
        RegistrationStatus.rejected => AppBadge(
            label: s.trStatusRejected,
            tone: AppBadgeTone.danger,
            icon: Icons.cancel_outlined,
          ),
        RegistrationStatus.waitlisted => AppBadge(
            label: s.trStatusWaitlisted,
            tone: AppBadgeTone.orange,
            icon: Icons.hourglass_empty,
          ),
        RegistrationStatus.withdrawn => AppBadge(
            label: s.trStatusWithdrawn,
            tone: AppBadgeTone.neutral,
            icon: Icons.undo,
          ),
      };
    }
    final reason = syncState == RegistrationSyncState.notAccepted ? syncReason : null;
    if (reason == null || reason.isEmpty) return badge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        badge,
        const SizedBox(height: AppSpacing.xs),
        Text(
          reason,
          style: context.appText.caption.copyWith(color: context.palette.danger),
        ),
      ],
    );
  }
}
