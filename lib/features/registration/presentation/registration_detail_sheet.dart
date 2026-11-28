import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/team/registration_models.dart';
import '../../../core/team/registration_providers.dart';
import '../../../core/team/registration_repository.dart';
import '../../../core/team/registration_rules.dart';
import '../../../core/team/team_image_store.dart';
import '../../../core/team/team_models.dart';
import '../../../core/team/tournament_info_source.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/neon_button.dart';
import '../../../core/widgets/player_tile.dart';
import '../../../core/widgets/registration_status_badge.dart';
import '../../../core/widgets/rule_issue_text.dart';
import '../../../core/widgets/team_image.dart';
import '../../tournament_format.dart';
import 'players_edit_sheet.dart';

/// Details of one registration. [organizerView] hides the team manager's
/// buttons and shows the contact number.
Future<void> showRegistrationDetailSheet(
  BuildContext context,
  Registration registration, {
  bool organizerView = false,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.palette.surface,
    builder: (_) => RegistrationDetailSheet(registration: registration, organizerView: organizerView),
  );
}

class RegistrationDetailSheet extends ConsumerWidget {
  const RegistrationDetailSheet({
    super.key,
    required this.registration,
    this.organizerView = false,
  });

  final Registration registration;
  final bool organizerView;

  String _eventText(AppStrings s, String event) => switch (event) {
        'submitted' => s.trEventSubmitted,
        'approved' => s.trStatusApproved,
        'rejected' => s.trStatusRejected,
        'waitlisted' => s.trStatusWaitlisted,
        'withdrawn' => s.trStatusWithdrawn,
        'players_changed' => s.trEventPlayersChanged,
        'team_changed' => s.trEventTeamChanged,
        _ => event,
      };

  Future<void> _withdraw(BuildContext context, WidgetRef ref) async {
    final s = context.s;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.palette.surface,
        title: Text(s.trWithdraw),
        content: Text(s.trWithdrawBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(s.trCancel)),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(s.trWithdraw)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(registrationRepositoryProvider).withdraw(registration.id);
      ref.invalidate(myRegistrationsProvider);
      navigator.pop();
    } on RegistrationException catch (e) {
      if (!context.mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(registrationErrorText(context, e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final t = context.appText;
    final s = context.s;
    final r = registration;
    final images = ref.watch(teamImageStoreProvider);
    final info = ref.watch(tournamentInfoProvider(r.tournamentId)).valueOrNull;
    final history = ref.watch(registrationHistoryProvider(r.id)).valueOrNull ?? const [];
    final canEdit = !organizerView &&
        (info == null
            ? r.status.isActive
            : RegistrationRules.canEditPlayers(tournament: info.status, registration: r.status));
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Row(
          children: [
            TeamImage(name: r.teamName, imageKey: TeamImageKeys.logo(r.teamId), path: r.logoPath),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.teamName, style: t.heading.copyWith(color: p.textPrimary)),
                  if (info != null && info.title.isNotEmpty)
                    Text(info.title, style: t.caption.copyWith(color: p.textSecondary)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        RegistrationStatusBadge(
          status: r.status,
          syncState: r.syncState,
          syncReason: r.syncReason,
        ),
        if (r.status == RegistrationStatus.rejected && r.rejectionReason != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(s.trRejectionReason, style: t.title.copyWith(color: p.textPrimary)),
          Text(r.rejectionReason!, style: t.body.copyWith(color: p.textSecondary)),
        ],
        if (organizerView && r.contactPhone != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text('${s.trContactPhone}: ${r.contactPhone}', style: t.body.copyWith(color: p.textPrimary)),
        ],
        if (r.description != null) ...[
          const SizedBox(height: AppSpacing.md),
          Text(s.trAbout, style: t.title.copyWith(color: p.textPrimary)),
          Text(r.description!, style: t.body.copyWith(color: p.textSecondary)),
        ],
        const SizedBox(height: AppSpacing.md),
        Text(s.trSquad, style: t.title.copyWith(color: p.textPrimary)),
        for (final pl in r.players)
          PlayerTile(
            name: pl.fullName,
            jerseyNumber: pl.jerseyNumber,
            position: pl.position,
            isCaptain: pl.isCaptain,
            photo: pl.photoPath == null ? null : images.get(TeamImageKeys.player(pl.id)),
          ),
        if (history.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text(s.trApplicationHistory, style: t.title.copyWith(color: p.textPrimary)),
          for (final e in history)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                '${dateRangeText(context, e.createdAt, null)} · ${_eventText(s, e.event)}'
                '${e.byName != null ? ' · ${e.byName}' : ''}'
                '${e.reason != null ? ' · ${e.reason}' : ''}',
                style: t.caption.copyWith(color: p.textSecondary),
              ),
            ),
        ],
        if (!organizerView) ...[
          const SizedBox(height: AppSpacing.lg),
          if (canEdit)
            NeonButton(
              label: s.trEditPlayer,
              icon: Icons.edit_outlined,
              style: NeonButtonStyle.outline,
              expand: true,
              onPressed: () => showPlayersEditSheet(
                context,
                registration: r,
                sport: info?.sport ?? TeamSport.football,
                min: info?.minPlayersOrDefault ?? 0,
                max: info?.maxPlayersOrDefault ?? RegistrationRules.hardMaxPlayers,
              ),
            ),
          if (RegistrationRules.canWithdraw(r.status)) ...[
            const SizedBox(height: AppSpacing.sm),
            NeonButton(
              label: s.trWithdraw,
              style: NeonButtonStyle.red,
              expand: true,
              onPressed: () => _withdraw(context, ref),
            ),
          ],
        ],
      ],
    );
  }
}
