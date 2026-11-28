import 'dart:typed_data';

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
import 'player_list_editor.dart';

/// Owner only: edit the saved player list of a team.
class TeamSquadPage extends ConsumerWidget {
  const TeamSquadPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(teamBundleProvider(id));
    return Scaffold(
      backgroundColor: context.palette.bgBase,
      appBar: BrandAppBar(title: s.trSquad),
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
  late List<TeamPlayer> _players = widget.bundle.players;
  Map<String, Uint8List> _photos = const {};
  bool _saving = false;
  bool _tried = false;

  Future<void> _save() async {
    if (_saving) return;
    final sport = widget.bundle.team.sport;
    if (RegistrationRules.validatePlayers(_players, sport).isNotEmpty) {
      setState(() => _tried = true);
      return;
    }
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final s = context.s;
    try {
      await ref.read(registrationRepositoryProvider).saveTeam(
            widget.bundle.team,
            _players,
            images: TeamImages(playerPhotos: _photos),
          );
      ref.invalidate(myTeamsProvider);
      ref.invalidate(teamBundleProvider(widget.bundle.team.id));
      messenger.showSnackBar(SnackBar(content: Text(s.trPlayersSaved)));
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
        PlayerListEditor(
          sport: widget.bundle.team.sport,
          players: _players,
          photos: _photos,
          showIssues: _tried,
          onChanged: (p, ph) => setState(() {
            _players = p;
            _photos = ph;
          }),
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
