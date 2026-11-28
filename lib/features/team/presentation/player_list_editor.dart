import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/team/registration_rules.dart';
import '../../../core/team/team_image_store.dart';
import '../../../core/team/team_models.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/neon_button.dart';
import '../../../core/widgets/player_tile.dart';
import '../../../core/widgets/rule_issue_text.dart';
import 'player_form_sheet.dart';

/// Header counter, add button and the list of players.
/// The parent owns the data and gets every change in [onChanged].
class PlayerListEditor extends ConsumerWidget {
  const PlayerListEditor({
    super.key,
    required this.sport,
    required this.players,
    required this.photos,
    required this.onChanged,
    this.min = 0,
    this.max = RegistrationRules.hardMaxPlayers,
    this.showIssues = false,
  });

  final TeamSport sport;
  final List<TeamPlayer> players;
  final Map<String, Uint8List> photos;
  final int min;
  final int max;
  final bool showIssues;
  final void Function(List<TeamPlayer> players, Map<String, Uint8List> photos)
      onChanged;

  Uint8List? _photoOf(WidgetRef ref, TeamPlayer p) =>
      photos[p.id] ??
      (p.photoPath == null
          ? null
          : ref.read(teamImageStoreProvider).get(TeamImageKeys.player(p.id)));

  Future<void> _open(
    BuildContext context,
    WidgetRef ref, {
    TeamPlayer? existing,
  }) async {
    final others = players.where((p) => p.id != existing?.id);
    final s = context.s;
    final messenger = ScaffoldMessenger.of(context);
    final result = await showPlayerFormSheet(
      context,
      sport: sport,
      usedJerseys: {for (final p in others) p.jerseyNumber},
      otherCaptainExists: others.any((p) => p.isCaptain),
      existing: existing,
      photo: existing == null ? null : _photoOf(ref, existing),
    );
    if (result == null) return;
    final newPhotos = Map<String, Uint8List>.of(photos);
    final photo = result.newPhoto;
    if (photo != null) newPhotos[result.player.id] = photo;
    if (result.removePhoto) newPhotos.remove(result.player.id);
    final withPhoto = {
      for (final p in [...others, result.player])
        if (newPhotos.containsKey(p.id) || p.photoPath != null) p.id,
    };
    if (withPhoto.length > RegistrationRules.maxPhotosPerRegistration) {
      messenger.showSnackBar(SnackBar(content: Text(s.trPhotoLimit)));
      return;
    }
    final next = <TeamPlayer>[
      for (final x in players)
        if (x.id == result.player.id)
          result.player
        else
          x.copyWith(isCaptain: result.player.isCaptain ? false : x.isCaptain),
    ];
    if (existing == null) next.add(result.player);
    onChanged([
      for (var i = 0; i < next.length; i++) next[i].copyWith(sortOrder: i),
    ], newPhotos);
  }

  void _remove(TeamPlayer p) {
    onChanged(
      [for (final x in players) if (x.id != p.id) x],
      Map<String, Uint8List>.of(photos)..remove(p.id),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final t = context.appText;
    final s = context.s;
    final issues = RegistrationRules.validatePlayers(players, sport, min: min, max: max);
    final outside = players.length < min || players.length > max;
    final limit = max < RegistrationRules.hardMaxPlayers
        ? max
        : RegistrationRules.hardMaxPlayers;
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.trPlayersCount(players.length, min, max),
            style: t.heading.copyWith(color: outside ? p.danger : p.textPrimary),
          ),
          const SizedBox(height: AppSpacing.md),
          NeonButton(
            label: s.trAddPlayer,
            icon: Icons.add,
            style: NeonButtonStyle.outline,
            onPressed: players.length >= limit ? null : () => _open(context, ref),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final player in players)
            PlayerTile(
              key: ValueKey(player.id),
              name: player.fullName,
              jerseyNumber: player.jerseyNumber,
              position: player.position,
              isCaptain: player.isCaptain,
              photo: _photoOf(ref, player),
              onEdit: () => _open(context, ref, existing: player),
              onDelete: () => _remove(player),
            ),
          if (showIssues)
            for (final issue in issues)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  ruleIssueText(context, issue, min: min, max: max),
                  style: t.caption.copyWith(color: p.danger),
                ),
              ),
        ],
      ),
    );
  }
}
