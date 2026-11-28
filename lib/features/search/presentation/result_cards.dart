import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/tournament/tournament_status.dart';
import '../../../core/widgets/app_badge.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/tournament_status_badge.dart';
import '../domain/search_filters.dart';
import '../domain/search_models.dart';
import 'search_format.dart';

IconData _sportIcon(String? sport) => sport == SearchSport.cricket.code
    ? Icons.sports_cricket
    : Icons.sports_soccer;

String? _sportName(AppStrings s, String? sport) {
  if (sport == SearchSport.football.code) return s.srFootball;
  if (sport == SearchSport.cricket.code) return s.srCricket;
  return null;
}

/// Square picture with a sport icon when there is no picture.
class _Thumb extends StatelessWidget {
  const _Thumb({required this.url, required this.sport});

  final String? url;
  final String? sport;

  static const double size = 72;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fallback = Container(
      width: size,
      height: size,
      color: p.surfaceRaised,
      alignment: Alignment.center,
      child: Icon(_sportIcon(sport), color: p.textMuted),
    );
    final u = url;
    return ClipRRect(
      borderRadius: AppRadius.mdAll,
      child: u == null
          ? fallback
          : Image.network(
              u,
              width: size,
              height: size,
              fit: BoxFit.cover,
              cacheWidth: (size * 3).round(),
              excludeFromSemantics: true,
              errorBuilder: (_, __, ___) => fallback,
              loadingBuilder: (context, child, progress) =>
                  progress == null ? child : fallback,
            ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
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
              style: context.appText.caption.copyWith(color: p.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

String _join(Iterable<String?> parts) =>
    parts.whereType<String>().where((e) => e.isNotEmpty).join(' · ');

/// One tournament in the results.
class TournamentResultCard extends StatelessWidget {
  const TournamentResultCard({super.key, required this.item, this.onTap});

  final TournamentSearchItem item;
  final VoidCallback? onTap;

  String? _dates(bool bn) {
    final a = item.startDate;
    final b = item.endDate;
    if (a == null && b == null) return null;
    if (a != null && b != null && a != b) {
      return '${formatDate(a, bangla: bn)} - ${formatDate(b, bangla: bn)}';
    }
    return formatDate((a ?? b)!, bangla: bn);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    final bn = isBangla(context);
    final status = TournamentStatus.tryFromCode(item.statusCode);
    final sport = _sportName(s, item.sport);
    final fee = item.entryFee;
    final prize = item.prizeTotal;
    final place = _join([item.villageName, item.areaName]);
    final dates = _dates(bn);
    final prizeText = (prize != null && prize > 0)
        ? s.srPrizeAmount(formatAmount(prize, bangla: bn))
        : item.prizeInfo;

    return MergeSemantics(
      child: GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Thumb(url: item.posterUrl, sport: item.sport),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.appText.heading
                        .copyWith(color: p.textPrimary),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      if (status != null) TournamentStatusBadge(status: status),
                      if (sport != null)
                        AppBadge(
                          label: sport,
                          tone: AppBadgeTone.neutral,
                          icon: _sportIcon(item.sport),
                        ),
                      if (fee != null)
                        AppBadge(
                          label: fee == 0
                              ? s.srFree
                              : s.srFeeAmount(formatAmount(fee, bangla: bn)),
                          tone: fee == 0
                              ? AppBadgeTone.success
                              : AppBadgeTone.orange,
                        ),
                    ],
                  ),
                  if (place.isNotEmpty)
                    _InfoLine(icon: Icons.place_outlined, text: place),
                  if (item.groundName != null)
                    _InfoLine(
                      icon: Icons.stadium_outlined,
                      text: item.groundName!,
                    ),
                  if (dates != null)
                    _InfoLine(icon: Icons.event_outlined, text: dates),
                  if (prizeText != null && prizeText.isNotEmpty)
                    _InfoLine(
                      icon: Icons.emoji_events_outlined,
                      text: prizeText,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One team in the results.
class TeamResultCard extends StatelessWidget {
  const TeamResultCard({super.key, required this.item, this.onTap});

  final TeamSearchItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    final sport = _sportName(s, item.sport);
    final place = _join([item.villageName, item.areaName]);
    return MergeSemantics(
      child: GlassCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Thumb(url: item.logoUrl, sport: item.sport),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.appText.heading
                        .copyWith(color: p.textPrimary),
                  ),
                  if (sport != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    AppBadge(
                      label: sport,
                      tone: AppBadgeTone.neutral,
                      icon: _sportIcon(item.sport),
                    ),
                  ],
                  if (place.isNotEmpty)
                    _InfoLine(icon: Icons.place_outlined, text: place),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
