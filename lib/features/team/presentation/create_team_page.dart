import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/current_user_provider.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/team/registration_providers.dart';
import '../../../core/team/registration_repository.dart';
import '../../../core/team/registration_rules.dart';
import '../../../core/team/team_models.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/util/uuid.dart';
import '../../../core/widgets/brand_app_bar.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/neon_button.dart';
import '../../../core/widgets/neon_stepper.dart';
import '../../../core/widgets/rule_issue_text.dart';
import 'player_list_editor.dart';
import 'team_form.dart';

/// Create a team: step 1 details, step 2 players. No tournament involved.
class CreateTeamPage extends ConsumerStatefulWidget {
  const CreateTeamPage({super.key});

  @override
  ConsumerState<CreateTeamPage> createState() => _CreateTeamPageState();
}

class _CreateTeamPageState extends ConsumerState<CreateTeamPage> {
  final String _teamId = newUuid();
  int _step = 0;
  bool _showErrors = false;
  bool _saving = false;
  TeamSport _sport = TeamSport.football;
  TeamFormData _form = const TeamFormData();
  List<TeamPlayer> _players = const [];
  Map<String, Uint8List> _photos = const {};

  List<RuleIssue> _teamIssues() => RegistrationRules.validateTeamStep(
        name: _form.name,
        description: _form.description,
        phone: _form.phone,
        hasLogo: true,
      );

  void _next() {
    if (_teamIssues().isNotEmpty) {
      setState(() => _showErrors = true);
      return;
    }
    setState(() {
      _step = 1;
      _showErrors = false;
    });
  }

  Future<void> _save(String ownerId) async {
    if (_saving) return;
    if (RegistrationRules.validatePlayers(_players, _sport).isNotEmpty) {
      setState(() => _showErrors = true);
      return;
    }
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final s = context.s;
    final router = GoRouter.of(context);
    try {
      final now = DateTime.now().toUtc();
      await ref.read(registrationRepositoryProvider).saveTeam(
            Team(
              id: _teamId,
              ownerId: ownerId,
              name: _form.name,
              sport: _sport,
              description: _form.description.isEmpty ? null : _form.description,
              area: _form.area,
              contactPhone: _form.phone.isEmpty ? null : _form.phone,
              createdAt: now,
              updatedAt: now,
            ),
            _players,
            images: TeamImages(logo: _form.logo, playerPhotos: _photos),
          );
      ref.invalidate(myTeamsProvider);
      messenger.showSnackBar(SnackBar(content: Text(s.trTeamSaved)));
      router.go(AppRoutes.myTeams);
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
    final s = context.s;
    final user = ref.watch(currentUserProvider);
    return Scaffold(
      backgroundColor: context.palette.bgBase,
      appBar: BrandAppBar(title: s.trCreateTeam),
      body: user == null
          ? Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: EmptyStateCard(icon: Icons.lock_outline, message: s.trSignInFirst),
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.screenH),
              children: [
                NeonStepper(labels: [s.trStepTeam, s.trStepPlayers], currentStep: _step),
                const SizedBox(height: AppSpacing.lg),
                if (_step == 0)
                  TeamForm(
                    initial: _form,
                    teamId: _teamId,
                    showErrors: _showErrors,
                    sport: _sport,
                    onSportChanged: (v) => setState(() {
                      _sport = v;
                      _players = const [];
                      _photos = const {};
                    }),
                    onChanged: (v) => _form = v,
                  )
                else
                  PlayerListEditor(
                    sport: _sport,
                    players: _players,
                    photos: _photos,
                    showIssues: _showErrors,
                    onChanged: (p, ph) => setState(() {
                      _players = p;
                      _photos = ph;
                    }),
                  ),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  children: [
                    if (_step == 1) ...[
                      Expanded(
                        child: NeonButton(
                          label: s.trBack,
                          style: NeonButtonStyle.outline,
                          onPressed: () => setState(() => _step = 0),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                    ],
                    Expanded(
                      child: NeonButton(
                        label: _step == 0 ? s.trNext : s.trSaveTeam,
                        isLoading: _saving,
                        onPressed: _step == 0 ? _next : () => _save(user.id),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}
