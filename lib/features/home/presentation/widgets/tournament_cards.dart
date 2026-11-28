import 'package:flutter/material.dart';

import '../../domain/tournament.dart';
import '../l10n/home_strings.dart';
import '../theme/home_tokens.dart';
import 'badges.dart';
import 'poster_image.dart';

String _semanticLabel(HomeStrings s, Tournament t) {
  final parts = <String>[
    t.name,
    s.sportName(t.sport),
    if (t.locationLabel != null && t.locationLabel!.trim().isNotEmpty)
      t.locationLabel!.trim(),
    if (t.startDate != null) s.date(t.startDate!),
    if (t.registration != RegistrationStatus.unknown)
      s.registrationLabel(t.registration),
  ];
  return parts.join(', ');
}

String? _location(Tournament t) {
  final v = t.locationLabel?.trim();
  return (v == null || v.isEmpty) ? null : v;
}

String? _organizer(HomeStrings s, Tournament t) {
  final v = t.organizerName?.trim();
  return (v == null || v.isEmpty) ? null : s.organizer(v);
}

/// Rounded, tappable surface shared by all card variants.
class _CardSurface extends StatelessWidget {
  const _CardSurface({
    required this.label,
    required this.onTap,
    required this.child,
    this.elevated = false,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      container: true,
      label: label,
      child: ExcludeSemantics(
        child: Material(
          color: HomeColors.card,
          elevation: elevated ? 6 : 0,
          shadowColor: HomeColors.scrim,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(HomeRadius.l),
          child: InkWell(onTap: onTap, child: child),
        ),
      ),
    );
  }
}

/// Standard card for horizontal tournament lists. Fixed width; the list height
/// comes from [heightFor] so it scales with the (clamped) text size.
class TournamentCard extends StatelessWidget {
  const TournamentCard({
    super.key,
    required this.tournament,
    required this.onTap,
    this.width = 264,
  });

  static const double _posterHeight = 148;

  static double heightFor(double textScale) =>
      _posterHeight + 56 + 142 * textScale;

  final Tournament tournament;
  final VoidCallback onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    final s = HomeStrings.of(context);
    final t = tournament;
    final location = _location(t);
    final organizer = _organizer(s, t);
    return SizedBox(
      width: width,
      child: _CardSurface(
        label: _semanticLabel(s, t),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              height: _posterHeight,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  PosterImage(url: t.posterUrl),
                  Positioned(
                    top: HomeSpacing.m,
                    left: HomeSpacing.m,
                    child: SportBadge(sport: t.sport, solid: true),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(HomeSpacing.m),
                // Never scrolls; only guarantees clipping instead of overflow.
                child: SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      RegistrationPill(status: t.registration),
                      if (t.registration != RegistrationStatus.unknown)
                        const SizedBox(height: HomeSpacing.s),
                      Text(
                        t.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: HomeText.cardTitle,
                      ),
                      const SizedBox(height: HomeSpacing.s),
                      if (location != null)
                        MetaRow(icon: Icons.place_outlined, text: location),
                      if (t.startDate != null)
                        MetaRow(
                          icon: Icons.event_outlined,
                          text: s.date(t.startDate!),
                        ),
                      if (organizer != null)
                        MetaRow(
                          icon: Icons.groups_2_outlined,
                          text: organizer,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact horizontal row card, used for ranked / dense vertical lists.
class CompactTournamentCard extends StatelessWidget {
  const CompactTournamentCard({
    super.key,
    required this.tournament,
    required this.onTap,
    this.rank,
  });

  final Tournament tournament;
  final VoidCallback onTap;

  /// 1-based position, shown only when provided.
  final int? rank;

  @override
  Widget build(BuildContext context) {
    final s = HomeStrings.of(context);
    final t = tournament;
    final location = _location(t);
    final teams = t.registeredTeams;
    return _CardSurface(
      label: _semanticLabel(s, t),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(HomeSpacing.m),
        child: Row(
          children: <Widget>[
            if (rank != null) ...<Widget>[
              SizedBox(
                width: 28,
                child: Text(
                  '${rank!}',
                  textAlign: TextAlign.center,
                  style: HomeText.section.copyWith(color: HomeColors.accent),
                ),
              ),
              const SizedBox(width: HomeSpacing.s),
            ],
            ClipRRect(
              borderRadius: BorderRadius.circular(HomeRadius.s),
              child: SizedBox(
                width: 72,
                height: 72,
                child: PosterImage(url: t.posterUrl),
              ),
            ),
            const SizedBox(width: HomeSpacing.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    t.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: HomeText.cardTitle,
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: HomeSpacing.s,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      SportBadge(sport: t.sport),
                      // Real count only; never fabricated.
                      if (teams != null && teams > 0)
                        InfoPill(
                          label: s.teamsRegistered(teams),
                          color: HomeColors.textSecondary,
                          icon: Icons.groups_2_outlined,
                        ),
                    ],
                  ),
                  if (location != null) ...<Widget>[
                    const SizedBox(height: 4),
                    MetaRow(icon: Icons.place_outlined, text: location),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Large hero card for the featured tournament.
class FeaturedTournamentCard extends StatelessWidget {
  const FeaturedTournamentCard({
    super.key,
    required this.tournament,
    required this.onTap,
  });

  static double heightFor(double textScale) =>
      244 * textScale.clamp(1.0, 1.4).toDouble();

  final Tournament tournament;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = HomeStrings.of(context);
    final t = tournament;

    final where = <String>[
      if (_location(t) != null) _location(t)!,
      if (t.startDate != null) s.date(t.startDate!),
    ].join(' • ');
    final extra = <String>[
      if (_organizer(s, t) != null) _organizer(s, t)!,
      if (t.prizeText != null && t.prizeText!.trim().isNotEmpty)
        s.prize(t.prizeText!.trim()),
    ].join(' • ');

    return SizedBox(
      height: heightFor(textScaleOf(context)),
      child: _CardSurface(
        label: _semanticLabel(s, t),
        onTap: onTap,
        elevated: true,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            PosterImage(url: t.posterUrl),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    HomeColors.scrim.withAlpha(20),
                    HomeColors.scrim.withAlpha(140),
                    HomeColors.scrim.withAlpha(240),
                  ],
                  stops: const <double>[0.1, 0.5, 1],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(HomeSpacing.l),
              child: SingleChildScrollView(
                reverse: true,
                physics: const NeverScrollableScrollPhysics(),
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          SportBadge(sport: t.sport, solid: true),
                          const SizedBox(width: HomeSpacing.s),
                          TournamentStatusPill(status: t.status),
                          const SizedBox(width: HomeSpacing.s),
                          Flexible(
                            child: RegistrationPill(status: t.registration),
                          ),
                        ],
                      ),
                      const SizedBox(height: HomeSpacing.s),
                      Text(
                        t.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: HomeText.featuredTitle,
                      ),
                      if (where.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 4),
                        Text(
                          where,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: HomeText.meta.copyWith(
                            color: HomeColors.textPrimary,
                          ),
                        ),
                      ],
                      if (extra.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          extra,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: HomeText.meta,
                        ),
                      ],
                      const SizedBox(height: HomeSpacing.m),
                      FilledButton.icon(
                        onPressed: onTap,
                        icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                        label: Text(s.viewDetails, style: HomeText.button),
                        style: FilledButton.styleFrom(
                          backgroundColor: HomeColors.accent,
                          foregroundColor: HomeColors.onAccent,
                          minimumSize: const Size(48, 44),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
