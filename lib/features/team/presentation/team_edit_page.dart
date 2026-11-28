import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/team/registration_providers.dart';
import '../../../core/team/registration_repository.dart';
import '../../../core/team/registration_rules.dart';
import '../../../core/team/team_models.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/brand_app_bar.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/neon_button.dart';
import '../../../core/widgets/rule_issue_text.dart';
import 'team_form.dart';

/// Owner only: edit team name, logo, about, area and contact.
class TeamEditPage extends ConsumerWidget {
  const TeamEditPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(teamBundleProvider(id));
    return Scaffold(
      backgroundColor: context.palette.bgBase,
      appBar: BrandAppBar(title: s.trEditTeam),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => _msg(s.trNotYourTeam),
        data: (b) => b == null ? _msg(s.trNotYourTeam) : _Editor(bundle: b),
      ),
    );
  }

  Widget _msg(String text) => Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: EmptyStateCard(icon: Icons.lock_outline, message: text),
      );
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({required this.bundle});

  final TeamBundle bundle;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late TeamFormData _form = TeamFormData(
    name: widget.bundle.team.name,
    description: widget.bundle.team.description ?? '',
    area: widget.bundle.team.area,
    phone: widget.bundle.team.contactPhone ?? '',
    existingLogoPath: widget.bundle.team.logoPath,
  );
  bool _saving = false;
  bool _tried = false;

  Future<void> _save() async {
    if (_saving) return;
    final issues = RegistrationRules.validateTeamStep(
      name: _form.name,
      description: _form.description,
      phone: _form.phone,
      hasLogo: true,
    );
    if (issues.isNotEmpty) {
      setState(() => _tried = true);
      return;
    }
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final s = context.s;
    try {
      final team = widget.bundle.team.copyWith(
        name: _form.name,
        description: _form.description.isEmpty ? null : _form.description,
        area: _form.area,
        contactPhone: _form.phone,
      );
      await ref.read(registrationRepositoryProvider).saveTeam(
            team,
            widget.bundle.players,
            images: TeamImages(logo: _form.logo),
          );
      ref.invalidate(myTeamsProvider);
      ref.invalidate(teamBundleProvider(team.id));
      messenger.showSnackBar(SnackBar(content: Text(s.trTeamSaved)));
    } on RegistrationException catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(registrationErrorText(context, e))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screenH),
      children: [
        TeamForm(
          initial: _form,
          teamId: widget.bundle.team.id,
          showErrors: _tried,
          onChanged: (v) => _form = v,
        ),
        const SizedBox(height: AppSpacing.xl),
        NeonButton(
          label: context.s.trSaveTeam,
          expand: true,
          isLoading: _saving,
          onPressed: _save,
        ),
      ],
    );
  }
}
