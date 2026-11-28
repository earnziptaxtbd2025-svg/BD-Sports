import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/team/registration_models.dart';
import '../../../core/team/registration_providers.dart';
import '../../../core/team/registration_repository.dart';
import '../../../core/team/registration_rules.dart';
import '../../../core/team/team_models.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/neon_button.dart';
import '../../../core/widgets/neon_text_field.dart';
import '../../../core/widgets/rule_issue_text.dart';
import '../../team/presentation/player_list_editor.dart';

/// The team manager changes players after submitting.
Future<void> showPlayersEditSheet(
  BuildContext context, {
  required Registration registration,
  required TeamSport sport,
  int min = 0,
  int max = RegistrationRules.hardMaxPlayers,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.palette.surface,
    builder: (_) => _PlayersEdit(registration: registration, sport: sport, min: min, max: max),
  );
}

class _PlayersEdit extends ConsumerStatefulWidget {
  const _PlayersEdit({
    required this.registration,
    required this.sport,
    required this.min,
    required this.max,
  });

  final Registration registration;
  final TeamSport sport;
  final int min;
  final int max;

  @override
  ConsumerState<_PlayersEdit> createState() => _PlayersEditState();
}

class _PlayersEditState extends ConsumerState<_PlayersEdit> {
  late List<TeamPlayer> _players = widget.registration.players;
  Map<String, Uint8List> _photos = const {};
  late bool _show = widget.registration.showPlayerPhotos;
  late final TextEditingController _about =
      TextEditingController(text: widget.registration.description ?? '');
  bool _saving = false;
  bool _tried = false;

  @override
  void dispose() {
    _about.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final issues = RegistrationRules.validatePlayers(
      _players,
      widget.sport,
      min: widget.min,
      max: widget.max,
    );
    if (issues.isNotEmpty || RegistrationRules.validateDescription(_about.text) != null) {
      setState(() => _tried = true);
      return;
    }
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final s = context.s;
    try {
      await ref.read(registrationRepositoryProvider).updatePlayers(
            registrationId: widget.registration.id,
            players: _players,
            showPlayerPhotos: _show,
            description: _about.text,
            images: TeamImages(playerPhotos: _photos),
          );
      ref.invalidate(myRegistrationsProvider);
      ref.invalidate(registrationHistoryProvider(widget.registration.id));
      messenger.showSnackBar(SnackBar(content: Text(s.trPlayersSaved)));
      navigator.pop();
    } on RegistrationException catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(registrationErrorText(context, e, min: widget.min, max: widget.max))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = context.appText;
    final s = context.s;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text(s.trEditPlayer, style: t.heading.copyWith(color: p.textPrimary)),
          Text(s.trPlayersChangeNote, style: t.caption.copyWith(color: p.textMuted)),
          const SizedBox(height: AppSpacing.md),
          NeonTextField(
            label: s.trTeamAbout,
            controller: _about,
            maxLength: RegistrationRules.descriptionMax,
            maxLines: 3,
            errorText: _tried && RegistrationRules.validateDescription(_about.text) != null
                ? s.trAboutTooLong
                : null,
          ),
          const SizedBox(height: AppSpacing.md),
          PlayerListEditor(
            sport: widget.sport,
            players: _players,
            photos: _photos,
            min: widget.min,
            max: widget.max,
            showIssues: _tried,
            onChanged: (pl, ph) => setState(() {
              _players = pl;
              _photos = ph;
            }),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeColor: p.accent,
            title: Text(s.trShowPhotos, style: t.body.copyWith(color: p.textPrimary)),
            subtitle: Text(s.trShowPhotosHint, style: t.caption.copyWith(color: p.textMuted)),
            value: _show,
            onChanged: (v) => setState(() => _show = v),
          ),
          const SizedBox(height: AppSpacing.md),
          NeonButton(label: s.trSaveTeam, expand: true, isLoading: _saving, onPressed: _save),
        ],
      ),
    );
  }
}
