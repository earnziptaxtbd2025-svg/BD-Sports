import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/current_user_provider.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/tournament/status_rules.dart';
import '../../../core/tournament/tournament_repository.dart';
import '../../../core/tournament/tournament_status_service.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/neon_button.dart';
import '../../../core/widgets/neon_text_field.dart';
import '../../../core/widgets/tournament_status_badge.dart';

/// Which action of a tournament is running now (null: none).
class StatusActionBusyNotifier
    extends FamilyNotifier<StatusActionKind?, String> {
  @override
  StatusActionKind? build(String arg) => null;

  void setBusy(StatusActionKind? kind) => state = kind;
}

final statusActionBusyProvider = NotifierProvider.family<
    StatusActionBusyNotifier, StatusActionKind?, String>(
  StatusActionBusyNotifier.new,
);

String statusActionLabel(AppStrings s, StatusActionKind kind) =>
    switch (kind) {
      StatusActionKind.submit => s.tsActionSubmit,
      StatusActionKind.withdraw => s.tsActionWithdraw,
      StatusActionKind.approve => s.tsActionApprove,
      StatusActionKind.reject => s.tsActionReject,
      StatusActionKind.openRegistration => s.tsActionOpenRegistration,
      StatusActionKind.closeRegistration => s.tsActionCloseRegistration,
      StatusActionKind.reopenRegistration => s.tsActionReopenRegistration,
      StatusActionKind.start => s.tsActionStart,
      StatusActionKind.complete => s.tsActionComplete,
      StatusActionKind.cancel => s.tsActionCancel,
    };

String statusActionHint(AppStrings s, StatusActionKind kind) =>
    switch (kind) {
      StatusActionKind.submit => s.tsHintSubmit,
      StatusActionKind.withdraw => s.tsHintWithdraw,
      StatusActionKind.approve => s.tsHintApprove,
      StatusActionKind.reject => s.tsHintReject,
      StatusActionKind.openRegistration => s.tsHintOpenRegistration,
      StatusActionKind.closeRegistration => s.tsHintCloseRegistration,
      StatusActionKind.reopenRegistration => s.tsHintReopenRegistration,
      StatusActionKind.start => s.tsHintStart,
      StatusActionKind.complete => s.tsHintComplete,
      StatusActionKind.cancel => s.tsHintCancel,
    };

NeonButtonStyle statusActionStyle(StatusActionKind kind) => switch (kind) {
      StatusActionKind.withdraw ||
      StatusActionKind.reject ||
      StatusActionKind.reopenRegistration =>
        NeonButtonStyle.outline,
      StatusActionKind.cancel => NeonButtonStyle.red,
      StatusActionKind.submit ||
      StatusActionKind.approve ||
      StatusActionKind.openRegistration ||
      StatusActionKind.closeRegistration ||
      StatusActionKind.start ||
      StatusActionKind.complete =>
        NeonButtonStyle.green,
    };

/// Heading, current status and one button per allowed change.
class StatusActionsCard extends ConsumerWidget {
  const StatusActionsCard({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final t = context.appText;
    final s = context.s;
    final status = ref.watch(tournamentStatusProvider(tournamentId));
    final user = ref.watch(currentUserProvider);
    final busy = ref.watch(statusActionBusyProvider(tournamentId));
    final actions = status == null
        ? const <StatusTransition>[]
        : StatusRules.allowedFrom(
            status,
            StatusRules.actorsFor(
              user,
              tournamentId,
              organizerId: ref
                  .watch(tournamentRepositoryProvider)
                  .byId(tournamentId)
                  ?.organizerId,
            ),
          );

    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                s.tsManageTitle,
                style: t.heading.copyWith(color: p.textPrimary),
              ),
              if (status != null) TournamentStatusBadge(status: status),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (actions.isEmpty)
            Text(
              s.tsNoActions,
              style: t.body.copyWith(color: p.textMuted),
            )
          else
            for (final action in actions)
              _ActionBlock(
                label: statusActionLabel(s, action.kind),
                hint: statusActionHint(s, action.kind),
                style: statusActionStyle(action.kind),
                loading: busy == action.kind,
                onPressed: () => _run(context, ref, action),
              ),
        ],
      ),
    );
  }

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    StatusTransition action,
  ) async {
    final busyProvider = statusActionBusyProvider(tournamentId);
    if (ref.read(busyProvider) != null) return;
    final busyNotifier = ref.read(busyProvider.notifier);
    final service = ref.read(tournamentStatusServiceProvider);
    final messenger = ScaffoldMessenger.of(context);
    final s = context.s;

    final answer = await showDialog<({String? reason})>(
      context: context,
      builder: (_) => _ConfirmDialog(
        title: statusActionLabel(s, action.kind),
        needsReason: action.requiresReason,
        style: statusActionStyle(action.kind),
      ),
    );
    if (answer == null || !context.mounted) return;
    if (ref.read(busyProvider) != null) return;

    busyNotifier.setBusy(action.kind);
    try {
      final result = await service.change(
        tournamentId,
        action.to,
        reason: answer.reason,
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(result.queued ? s.tsChangeQueued : s.tsChangeSaved),
        ),
      );
    } on StatusChangeDenied catch (e) {
      final text = switch (e.kind) {
        StatusChangeDeniedKind.notAllowed => s.tsDenied,
        StatusChangeDeniedKind.illegalTransition => s.tsIllegal,
        StatusChangeDeniedKind.reasonRequired => s.tsReasonTooShort,
        StatusChangeDeniedKind.checkFailed => e.reason ?? s.tsIllegal,
      };
      messenger.showSnackBar(SnackBar(content: Text(text)));
    } finally {
      busyNotifier.setBusy(null);
    }
  }
}

class _ActionBlock extends StatelessWidget {
  const _ActionBlock({
    required this.label,
    required this.hint,
    required this.style,
    required this.loading,
    required this.onPressed,
  });

  final String label;
  final String hint;
  final NeonButtonStyle style;
  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NeonButton(
            label: label,
            onPressed: onPressed,
            style: style,
            isLoading: loading,
            expand: true,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            hint,
            style: context.appText.caption.copyWith(color: p.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({
    required this.title,
    required this.needsReason,
    required this.style,
  });

  final String title;
  final bool needsReason;
  final NeonButtonStyle style;

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onText);
  }

  void _onText() => setState(() {});

  @override
  void dispose() {
    _controller
      ..removeListener(_onText)
      ..dispose();
    super.dispose();
  }

  bool get _valid =>
      !widget.needsReason || StatusRules.isValidReason(_controller.text);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = context.appText;
    final s = context.s;
    return AlertDialog(
      backgroundColor: p.surface,
      title: Text(widget.title, style: t.heading.copyWith(color: p.textPrimary)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.tsConfirmBody,
              style: t.body.copyWith(color: p.textSecondary),
            ),
            if (widget.needsReason) ...[
              const SizedBox(height: AppSpacing.md),
              Form(
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: NeonTextField(
                  label: s.tsReasonLabel,
                  hint: s.tsReasonHint,
                  controller: _controller,
                  validator: (value) =>
                      StatusRules.isValidReason(value) ? null : s.tsReasonTooShort,
                  isRequired: true,
                  maxLength: 300,
                  maxLines: 3,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            MaterialLocalizations.of(context).cancelButtonLabel,
            style: t.button.copyWith(color: p.textSecondary),
          ),
        ),
        NeonButton(
          label: s.tsConfirmYes,
          style: widget.style,
          onPressed: _valid
              ? () => Navigator.of(context).pop((
                    reason: widget.needsReason
                        ? StatusRules.cleanReason(_controller.text)
                        : null,
                  ))
              : null,
        ),
      ],
    );
  }
}
