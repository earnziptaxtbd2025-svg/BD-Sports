import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/current_user_provider.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/team/registration_draft_store.dart';
import '../../../core/team/registration_models.dart';
import '../../../core/team/registration_providers.dart';
import '../../../core/team/registration_repository.dart';
import '../../../core/team/registration_rules.dart';
import '../../../core/team/team_models.dart';
import '../../../core/network/connectivity_providers.dart';
import '../../../core/team/tournament_info_source.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/tournament_status_badge.dart';
import '../../../core/widgets/brand_app_bar.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/neon_button.dart';
import '../../../core/widgets/neon_stepper.dart';
import '../../../core/widgets/rule_issue_text.dart';
import 'wizard_steps/step_players.dart';
import 'wizard_steps/step_review.dart';
import 'wizard_steps/step_submit.dart';
import 'wizard_steps/step_team.dart';
import 'wizard_steps/step_tournament.dart';

/// The five-step registration wizard.
class RegistrationWizardPage extends ConsumerStatefulWidget {
  const RegistrationWizardPage({super.key, required this.id});

  final String id;

  @override
  ConsumerState<RegistrationWizardPage> createState() => _WizardState();
}

class _WizardState extends ConsumerState<RegistrationWizardPage> {
  bool _showErrors = false;
  bool _submitting = false;
  bool _allowPop = false;
  SubmitResult? _result;

  Future<void> _askLeave() async {
    final s = context.s;
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.palette.surface,
        title: Text(s.trLeaveTitle),
        content: Text(s.trLeaveBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(s.trStay)),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(s.trLeave)),
        ],
      ),
    );
    if (leave != true || !mounted) return;
    setState(() => _allowPop = true);
    await Future<void>.delayed(Duration.zero);
    if (mounted) Navigator.of(context).maybePop();
  }

  List<RuleIssue> _issues(int step, RegistrationDraft d, RegistrationTournamentInfo info) {
    switch (step) {
      case 1:
        return RegistrationRules.validateTeamStep(
          name: d.teamName,
          description: d.description,
          phone: d.contactPhone,
          hasLogo: d.hasLogo,
        );
      case 2:
        return RegistrationRules.validatePlayers(
          d.players,
          info.sport,
          min: info.minPlayersOrDefault,
          max: info.maxPlayersOrDefault,
        );
      default:
        return const [];
    }
  }

  void _next(RegistrationDraft d, RegistrationTournamentInfo info) {
    if (d.step == 0 && !d.accepted) return;
    if (_issues(d.step, d, info).isNotEmpty) {
      setState(() => _showErrors = true);
      return;
    }
    setState(() => _showErrors = false);
    ref.read(registrationDraftProvider(widget.id).notifier).setStep(d.step + 1);
  }

  Future<void> _submit(RegistrationTournamentInfo info) async {
    if (_submitting) return;
    final user = ref.read(currentUserProvider);
    final messenger = ScaffoldMessenger.of(context);
    final s = context.s;
    if (user == null) {
      messenger.showSnackBar(SnackBar(content: Text(s.trSignInFirst)));
      return;
    }
    setState(() => _submitting = true);
    try {
      final d = ref.read(registrationDraftProvider(widget.id));
      final now = DateTime.now().toUtc();
      final result = await ref.read(registrationRepositoryProvider).submit(
            SubmitRequest(
              registrationId: d.registrationId,
              tournamentId: widget.id,
              team: Team(
                id: d.teamId,
                ownerId: user.id,
                name: d.teamName,
                sport: info.sport,
                logoPath: d.logoPath,
                description: d.description.isEmpty ? null : d.description,
                area: d.area,
                contactPhone: d.contactPhone,
                createdAt: d.createdAt ?? now,
                updatedAt: now,
              ),
              players: d.players,
              showPlayerPhotos: d.showPhotos,
              images: TeamImages(logo: d.logo, playerPhotos: d.playerPhotos),
            ),
          );
      if (!mounted) return;
      await ref.read(registrationDraftProvider(widget.id).notifier).clear();
      ref.invalidate(myRegistrationsProvider);
      ref.invalidate(myTeamsProvider);
      if (mounted) setState(() => _result = result);
    } on RegistrationException catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(registrationErrorText(
            context,
            e,
            min: info.minPlayersOrDefault,
            max: info.maxPlayersOrDefault,
          )),
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _message(String text, {IconData icon = Icons.info_outline}) => Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: EmptyStateCard(icon: icon, message: text),
      );

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final info = ref.watch(tournamentInfoProvider(widget.id));
    final draft = ref.watch(registrationDraftProvider(widget.id));
    final approved = ref.watch(approvedTeamsProvider(widget.id)).valueOrNull?.length ?? 0;
    final online = asOnline(ref.watch(internetReachableProvider));
    final dirty = _result == null && !draft.isEmpty;
    return PopScope(
      canPop: _allowPop || !dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _askLeave();
      },
      child: Scaffold(
        backgroundColor: context.palette.bgBase,
        appBar: BrandAppBar(title: s.trWizardTitle),
        body: info.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => _message(s.trTournamentUnavailable),
          data: (t) {
            if (t == null) return _message(s.trTournamentUnavailable);
            if (!RegistrationRules.isOpen(t, DateTime.now())) {
              return _message(s.trClosed, icon: Icons.lock_outline);
            }
            return _body(context, t, draft, approved, online);
          },
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    RegistrationTournamentInfo info,
    RegistrationDraft d,
    int approved,
    bool online,
  ) {
    final s = context.s;
    final step = _result != null ? 4 : d.step;
    final Widget content = switch (step) {
      0 => StepTournament(
          info: info,
          approved: approved,
          accepted: d.accepted,
          onAccepted: ref.read(registrationDraftProvider(widget.id).notifier).setAccepted,
        ),
      1 => StepTeam(tournamentId: widget.id, sport: info.sport, showErrors: _showErrors),
      2 => StepPlayers(info: info, showErrors: _showErrors),
      3 => StepReview(info: info),
      _ => StepSubmit(
          submitting: _submitting,
          onSubmit: () => _submit(info),
          result: _result,
          online: online,
        ),
    };
    final canNext = step != 0 || d.accepted;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenH),
      children: [
        _Banner(info: info),
        const SizedBox(height: AppSpacing.md),
        NeonStepper(
          labels: [s.trStepTournament, s.trStepTeam, s.trStepPlayers, s.trStepReview, s.trStepSubmit],
          currentStep: step,
        ),
        if (_result == null && !d.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Row(
              children: [
                Icon(Icons.save_outlined, size: 16, color: context.palette.textMuted),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    s.trDraftSaved,
                    style: context.appText.caption.copyWith(color: context.palette.textMuted),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.lg),
        content,
        if (_result == null) ...[
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: [
              if (step > 0) ...[
                Expanded(
                  child: NeonButton(
                    label: s.trBack,
                    style: NeonButtonStyle.outline,
                    onPressed: () => ref
                        .read(registrationDraftProvider(widget.id).notifier)
                        .setStep(step - 1),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
              ],
              if (step < 4)
                Expanded(
                  child: NeonButton(
                    label: s.trNext,
                    onPressed: canNext ? () => _next(d, info) : null,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Header of the wizard: tournament title and status.
class _Banner extends StatelessWidget {
  const _Banner({required this.info});

  final RegistrationTournamentInfo info;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = context.appText;
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      borderColor: p.accent,
      child: Row(
        children: [
          Icon(Icons.how_to_reg_outlined, color: p.accent, size: 32),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.s.trWizardTitle, style: t.caption.copyWith(color: p.textSecondary)),
                Text(info.title, style: t.heading.copyWith(color: p.textPrimary)),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          TournamentStatusBadge(status: info.status),
        ],
      ),
    );
  }
}
