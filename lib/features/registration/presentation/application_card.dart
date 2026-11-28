import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/team/registration_models.dart';
import '../../../core/team/registration_rules.dart';
import '../../../core/team/team_models.dart';
import '../../../core/widgets/neon_button.dart';
import '../../../core/widgets/registration_status_badge.dart';
import '../../../core/widgets/rule_issue_text.dart';
import '../../../core/widgets/team_card.dart';
import '../../../core/widgets/team_image.dart';

/// One team application with the buttons that fit its status.
class ApplicationCard extends StatelessWidget {
  const ApplicationCard({
    super.key,
    required this.registration,
    required this.hasFreePlace,
    required this.busy,
    required this.onView,
    required this.onDecide,
  });

  final Registration registration;
  final bool hasFreePlace;
  final bool busy;
  final VoidCallback onView;
  final void Function(RegistrationDecision decision) onDecide;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final r = registration;
    final allowed = RegistrationRules.nextAllowedDecisions(r.status);
    Widget button(String label, NeonButtonStyle style, RegistrationDecision d) =>
        NeonButton(
          label: label,
          style: style,
          isLoading: busy,
          onPressed: busy ? null : () => onDecide(d),
        );
    return TeamCard(
      name: r.teamName,
      leading: TeamImage(name: r.teamName, imageKey: TeamImageKeys.logo(r.teamId), path: r.logoPath),
      areaText: areaSummaryText(context, r.area),
      captainName: r.captainName,
      playerCount: r.players.length,
      contactPhone: r.contactPhone,
      badge: RegistrationStatusBadge(
        status: r.status,
        syncState: r.syncState,
        syncReason: r.syncReason,
      ),
      actions: [
        NeonButton(label: s.trViewTeam, style: NeonButtonStyle.outline, onPressed: onView),
        if (allowed.contains(RegistrationDecision.approve) && hasFreePlace)
          button(s.trApprove, NeonButtonStyle.green, RegistrationDecision.approve),
        if (allowed.contains(RegistrationDecision.reject))
          button(s.trReject, NeonButtonStyle.red, RegistrationDecision.reject),
        if (allowed.contains(RegistrationDecision.waitlist))
          button(s.trMoveToWaiting, NeonButtonStyle.outline, RegistrationDecision.waitlist),
      ],
    );
  }
}
