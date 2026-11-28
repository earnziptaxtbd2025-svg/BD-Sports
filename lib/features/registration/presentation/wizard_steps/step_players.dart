import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/team/registration_draft_store.dart';
import '../../../../core/team/registration_models.dart';
import '../../../../core/theme/app_palette.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../team/presentation/player_list_editor.dart';

/// Step 3: the player list and the "show photos" switch.
class StepPlayers extends ConsumerWidget {
  const StepPlayers({
    super.key,
    required this.info,
    required this.showErrors,
  });

  final RegistrationTournamentInfo info;
  final bool showErrors;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final t = context.appText;
    final s = context.s;
    final draft = ref.watch(registrationDraftProvider(info.id));
    final notifier = ref.read(registrationDraftProvider(info.id).notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlayerListEditor(
          sport: info.sport,
          players: draft.players,
          photos: draft.playerPhotos,
          min: info.minPlayersOrDefault,
          max: info.maxPlayersOrDefault,
          showIssues: showErrors,
          onChanged: notifier.setPlayers,
        ),
        const SizedBox(height: AppSpacing.md),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeColor: p.accent,
          title: Text(s.trShowPhotos, style: t.body.copyWith(color: p.textPrimary)),
          subtitle: Text(s.trShowPhotosHint, style: t.caption.copyWith(color: p.textMuted)),
          value: draft.showPhotos,
          onChanged: notifier.setShowPhotos,
        ),
      ],
    );
  }
}
