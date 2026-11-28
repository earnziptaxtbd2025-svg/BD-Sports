import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_spacing.dart';
import '../../../core/tournament/tournament_status_service.dart';
import '../../../core/widgets/tournament_status_timeline.dart';
import 'status_actions_card.dart';
import 'status_history_card.dart';

/// Timeline, actions and history. Later steps embed this one widget.
class TournamentStatusPanel extends ConsumerWidget {
  const TournamentStatusPanel({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(tournamentStatusProvider(tournamentId));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (status != null) ...[
          TournamentStatusTimeline(status: status),
          const SizedBox(height: AppSpacing.lg),
        ],
        StatusActionsCard(tournamentId: tournamentId),
        const SizedBox(height: AppSpacing.lg),
        StatusHistoryCard(tournamentId: tournamentId),
      ],
    );
  }
}
