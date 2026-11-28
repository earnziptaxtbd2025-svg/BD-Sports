import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../tournament/tournament_status.dart';
import 'app_badge.dart';

/// Words for a status, in the current language.
String tournamentStatusLabel(AppStrings s, TournamentStatus status) =>
    switch (status) {
      TournamentStatus.draft => s.tsDraft,
      TournamentStatus.pendingApproval => s.tsPendingApproval,
      TournamentStatus.published => s.tsPublished,
      TournamentStatus.registrationOpen => s.tsRegistrationOpen,
      TournamentStatus.registrationClosed => s.tsRegistrationClosed,
      TournamentStatus.ongoing => s.tsOngoing,
      TournamentStatus.completed => s.tsCompleted,
      TournamentStatus.cancelled => s.tsCancelled,
    };

AppBadgeTone tournamentStatusTone(TournamentStatus status) => switch (status) {
      TournamentStatus.draft => AppBadgeTone.neutral,
      TournamentStatus.pendingApproval => AppBadgeTone.warning,
      TournamentStatus.published => AppBadgeTone.orange,
      TournamentStatus.registrationOpen => AppBadgeTone.success,
      TournamentStatus.registrationClosed => AppBadgeTone.warning,
      TournamentStatus.ongoing => AppBadgeTone.purple,
      TournamentStatus.completed => AppBadgeTone.blue,
      TournamentStatus.cancelled => AppBadgeTone.danger,
    };

IconData tournamentStatusIcon(TournamentStatus status) => switch (status) {
      TournamentStatus.draft => Icons.edit_note,
      TournamentStatus.pendingApproval => Icons.schedule,
      TournamentStatus.published => Icons.campaign_outlined,
      TournamentStatus.registrationOpen => Icons.check_circle_outline,
      TournamentStatus.registrationClosed => Icons.lock_outline,
      TournamentStatus.ongoing => Icons.sensors,
      TournamentStatus.completed => Icons.emoji_events_outlined,
      TournamentStatus.cancelled => Icons.cancel_outlined,
    };

/// Small pill that shows a tournament status.
class TournamentStatusBadge extends StatelessWidget {
  const TournamentStatusBadge({super.key, required this.status});

  final TournamentStatus status;

  @override
  Widget build(BuildContext context) {
    return AppBadge(
      label: tournamentStatusLabel(context.s, status),
      tone: tournamentStatusTone(status),
      icon: tournamentStatusIcon(status),
    );
  }
}
