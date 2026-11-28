import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'app_badge.dart';
import 'jersey_badge.dart';
import 'position_chip.dart';
import 'user_avatar.dart';

/// One row of a player list.
class PlayerTile extends StatelessWidget {
  const PlayerTile({
    super.key,
    required this.name,
    required this.jerseyNumber,
    required this.position,
    this.isCaptain = false,
    this.photo,
    this.onEdit,
    this.onDelete,
  });

  final String name;
  final int jerseyNumber;
  final String position;
  final bool isCaptain;
  final Uint8List? photo;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          UserAvatar(name: name, photo: photo, size: 40),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.appText.body.copyWith(color: p.textPrimary),
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    PositionChip(code: position),
                    if (isCaptain)
                      AppBadge(
                        label: s.trCaptainChip,
                        tone: AppBadgeTone.orange,
                        icon: Icons.workspace_premium_outlined,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          JerseyBadge(number: jerseyNumber),
          if (onEdit != null)
            IconButton(
              tooltip: s.trEditPlayer,
              onPressed: onEdit,
              icon: Icon(Icons.edit_outlined, color: p.textSecondary),
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTap,
                minHeight: AppSpacing.minTap,
              ),
            ),
          if (onDelete != null)
            IconButton(
              tooltip: s.trRemovePlayer,
              onPressed: onDelete,
              icon: Icon(Icons.delete_outline, color: p.danger),
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTap,
                minHeight: AppSpacing.minTap,
              ),
            ),
        ],
      ),
    );
  }
}
