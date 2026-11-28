import 'package:flutter/material.dart';

import '../../domain/match_summary.dart';
import '../l10n/home_strings.dart';
import '../theme/home_tokens.dart';
import 'badges.dart';
import 'poster_image.dart';

/// Schedule card: teams, time, tournament, venue and status. It shows no
/// scores; those arrive with the Phase 2 Live Score Engine.
class MatchCard extends StatelessWidget {
  const MatchCard({
    super.key,
    required this.match,
    this.onTap,
    this.width = 300,
  });

  static double heightFor(double textScale) => 96 + 92 * textScale;

  final MatchSummary match;

  /// When null the card is purely informational (no ripple, no button role).
  final VoidCallback? onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    final s = HomeStrings.of(context);
    final m = match;
    final venue = m.venue?.trim();
    final label = <String>[
      '${m.teamA} ${s.versus} ${m.teamB}',
      s.time(m.startsAt),
      m.tournamentName,
      if (venue != null && venue.isNotEmpty) venue,
      s.matchStatusLabel(m.status),
    ].where((e) => e.isNotEmpty).join(', ');

    final content = Padding(
      padding: const EdgeInsets.all(HomeSpacing.m),
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(sportIcon(m.sport), size: 16, color: sportColor(m.sport)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    m.tournamentName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HomeText.caption,
                  ),
                ),
                const SizedBox(width: HomeSpacing.s),
                MatchStatusPill(status: m.status),
              ],
            ),
            const SizedBox(height: HomeSpacing.m),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: _Team(name: m.teamA, logoUrl: m.teamALogoUrl),
                ),
                SizedBox(
                  width: 84,
                  child: Column(
                    children: <Widget>[
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          s.time(m.startsAt),
                          maxLines: 1,
                          style: HomeText.cardTitle,
                        ),
                      ),
                      Text(s.versus, style: HomeText.caption),
                    ],
                  ),
                ),
                Expanded(
                  child: _Team(name: m.teamB, logoUrl: m.teamBLogoUrl),
                ),
              ],
            ),
            if (venue != null && venue.isNotEmpty) ...<Widget>[
              const SizedBox(height: HomeSpacing.m),
              MetaRow(icon: Icons.stadium_outlined, text: venue),
            ],
          ],
        ),
      ),
    );

    return SizedBox(
      width: width,
      child: Semantics(
        button: onTap != null,
        container: true,
        label: label,
        child: ExcludeSemantics(
          child: Material(
            color: HomeColors.card,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(HomeRadius.l),
            child: onTap == null
                ? content
                : InkWell(onTap: onTap, child: content),
          ),
        ),
      ),
    );
  }
}

class _Team extends StatelessWidget {
  const _Team({required this.name, required this.logoUrl});

  final String name;
  final String? logoUrl;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        TeamLogo(name: name, url: logoUrl),
        const SizedBox(height: 6),
        Text(
          name,
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: HomeText.body.copyWith(
            color: HomeColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
