import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'glass_card.dart';

/// Card for a team or a registration: logo, name, area, captain, players,
/// a badge and optional buttons.
class TeamCard extends StatelessWidget {
  const TeamCard({
    super.key,
    required this.name,
    required this.leading,
    this.areaText,
    this.captainName,
    this.playerCount,
    this.badge,
    this.contactPhone,
    this.actions = const [],
    this.onTap,
  });

  final String name;
  final Widget leading;
  final String? areaText;
  final String? captainName;
  final int? playerCount;
  final Widget? badge;
  final String? contactPhone;
  final List<Widget> actions;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = context.appText;
    final s = context.s;
    Widget line(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 16, color: p.textMuted),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: t.caption.copyWith(color: p.textSecondary),
                ),
              ),
            ],
          ),
        );
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leading,
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: t.heading.copyWith(color: p.textPrimary),
                    ),
                    if (areaText != null && areaText!.isNotEmpty)
                      line(Icons.place_outlined, areaText!),
                    if (captainName != null && captainName!.isNotEmpty)
                      line(Icons.workspace_premium_outlined, s.trCaptainLabel(captainName!)),
                    if (playerCount != null)
                      line(Icons.groups_outlined, s.trPlayersLabel(playerCount!)),
                    if (contactPhone != null && contactPhone!.isNotEmpty)
                      line(Icons.phone_outlined, contactPhone!),
                    if (badge != null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: badge,
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: actions),
          ],
        ],
      ),
    );
  }
}
