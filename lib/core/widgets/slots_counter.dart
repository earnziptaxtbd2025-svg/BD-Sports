import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'glass_card.dart';

/// "8 / 16 teams" card.
class SlotsCounter extends StatelessWidget {
  const SlotsCounter({super.key, required this.approved, required this.limit});

  final int approved;
  final int? limit;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    final full = limit != null && approved >= limit!;
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      borderColor: full ? p.danger : null,
      child: Row(
        children: [
          Icon(full ? Icons.lock_outline : Icons.groups_outlined,
              color: full ? p.danger : p.accent),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              limit == null ? s.trPlayersLabel(approved) : s.trSlots(approved, limit!),
              style: context.appText.heading.copyWith(color: p.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
