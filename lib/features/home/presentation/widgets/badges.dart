import 'package:flutter/material.dart';

import '../../domain/match_summary.dart';
import '../../domain/sport.dart';
import '../../domain/tournament.dart';
import '../l10n/home_strings.dart';
import '../theme/home_tokens.dart';

class InfoPill extends StatelessWidget {
  const InfoPill({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.solid = false,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final foreground = solid ? HomeColors.onAccent : color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: solid ? color : color.withAlpha(36),
        borderRadius: BorderRadius.circular(HomeRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: foreground),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: HomeText.pill.copyWith(color: foreground),
            ),
          ),
        ],
      ),
    );
  }
}

IconData sportIcon(Sport sport) =>
    sport == Sport.football ? Icons.sports_soccer : Icons.sports_cricket;

Color sportColor(Sport sport) =>
    sport == Sport.football ? HomeColors.accent : HomeColors.accentSecondary;

class SportBadge extends StatelessWidget {
  const SportBadge({super.key, required this.sport, this.solid = false});

  final Sport sport;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    return InfoPill(
      label: HomeStrings.of(context).sportName(sport),
      color: sportColor(sport),
      icon: sportIcon(sport),
      solid: solid,
    );
  }
}

class RegistrationPill extends StatelessWidget {
  const RegistrationPill({super.key, required this.status});

  final RegistrationStatus status;

  @override
  Widget build(BuildContext context) {
    if (status == RegistrationStatus.unknown) return const SizedBox.shrink();
    final color = switch (status) {
      RegistrationStatus.open => HomeColors.success,
      RegistrationStatus.closed => HomeColors.error,
      RegistrationStatus.notStarted => HomeColors.warning,
      RegistrationStatus.unknown => HomeColors.textSecondary,
    };
    return InfoPill(
      label: HomeStrings.of(context).registrationLabel(status),
      color: color,
    );
  }
}

class TournamentStatusPill extends StatelessWidget {
  const TournamentStatusPill({super.key, required this.status});

  final TournamentStatus status;

  @override
  Widget build(BuildContext context) {
    final label = HomeStrings.of(context).tournamentStatusLabel(status);
    if (label.isEmpty) return const SizedBox.shrink();
    return InfoPill(
      label: label,
      color: status == TournamentStatus.ongoing
          ? HomeColors.accent
          : HomeColors.accentSecondary,
    );
  }
}

class MatchStatusPill extends StatelessWidget {
  const MatchStatusPill({super.key, required this.status});

  final MatchStatus status;

  @override
  Widget build(BuildContext context) {
    final label = HomeStrings.of(context).matchStatusLabel(status);
    if (label.isEmpty) return const SizedBox.shrink();
    final color = switch (status) {
      MatchStatus.live => HomeColors.error,
      MatchStatus.scheduled => HomeColors.accentSecondary,
      MatchStatus.completed => HomeColors.textSecondary,
      MatchStatus.postponed => HomeColors.warning,
      MatchStatus.cancelled => HomeColors.error,
      MatchStatus.unknown => HomeColors.textSecondary,
    };
    return InfoPill(label: label, color: color);
  }
}

/// Icon + single-line text used for location / date / organizer lines.
class MetaRow extends StatelessWidget {
  const MetaRow({super.key, required this.icon, required this.text, this.style});

  final IconData icon;
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 14, color: HomeColors.textSecondary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style ?? HomeText.meta,
          ),
        ),
      ],
    );
  }
}
