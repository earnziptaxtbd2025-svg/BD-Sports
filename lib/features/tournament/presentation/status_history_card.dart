import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/tournament/status_change.dart';
import '../../../core/tournament/tournament_status_service.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/tournament_status_badge.dart';

/// List of the last status changes, newest first.
class StatusHistoryCard extends ConsumerWidget {
  const StatusHistoryCard({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final s = context.s;
    final changes = ref.watch(statusHistoryProvider(tournamentId));
    final shown = changes.take(50).toList();

    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.tsHistoryTitle,
            style: context.appText.heading.copyWith(color: p.textPrimary),
          ),
          const SizedBox(height: AppSpacing.md),
          if (shown.isEmpty)
            Text(
              s.tsHistoryEmpty,
              style: context.appText.body.copyWith(color: p.textMuted),
            )
          else
            for (var i = 0; i < shown.length; i++) ...[
              if (i > 0)
                Divider(color: p.divider, height: AppSpacing.lg * 2),
              _HistoryRow(change: shown[i]),
            ],
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.change});

  final StatusChange change;

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// Device local time as day/month/year hour:minute.
  static String _format(DateTime at) {
    final d = at.toLocal();
    return '${_two(d.day)}/${_two(d.month)}/${d.year} '
        '${_two(d.hour)}:${_two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = context.appText;
    final s = context.s;
    final name = change.byName;
    final reason = change.reason == StatusChange.serverRefusedReason
        ? s.tsChangeRefused
        : change.reason;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TournamentStatusBadge(status: change.to),
            Text(
              _format(change.at),
              style: t.caption.copyWith(color: p.textMuted),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          s.tsFromTo(
            tournamentStatusLabel(s, change.from),
            tournamentStatusLabel(s, change.to),
          ),
          style: t.body.copyWith(color: p.textSecondary),
        ),
        if (name != null && name.isNotEmpty)
          Text(
            s.tsByWho(name),
            style: t.caption.copyWith(color: p.textMuted),
          ),
        if (reason != null && reason.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text(
              reason,
              style: t.body.copyWith(color: p.textPrimary),
            ),
          ),
      ],
    );
  }
}
