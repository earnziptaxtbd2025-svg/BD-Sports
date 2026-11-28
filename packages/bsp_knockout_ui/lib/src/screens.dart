import 'package:bsp_knockout_core/bsp_knockout_core.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'theme.dart';
import 'widgets.dart';

/// Public, read-only bracket of a tournament.
class KnockoutPublicScreen extends StatelessWidget {
  const KnockoutPublicScreen({super.key, required this.api, required this.tournamentId, this.onOpenMatch});

  final KnockoutApi api;
  final String tournamentId;
  final void Function(MatchDto match)? onOpenMatch;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: KbColors.bgDeep,
        appBar: AppBar(backgroundColor: const Color(0xFF07142F), foregroundColor: KbColors.tx, title: Text('Knockout bracket', style: kbText(size: 17))),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(10),
            child: KnockoutBracketView(api: api, tournamentId: tournamentId, onOpenMatch: onOpenMatch),
          ),
        ),
      );
}

/// Organizer console: action queue, bracket, correction conflicts, history. The backend re-checks every permission.
class KnockoutOrganizerScreen extends StatelessWidget {
  const KnockoutOrganizerScreen({super.key, required this.api, required this.tournamentId, this.onOpenMatch});

  final KnockoutApi api;
  final String tournamentId;

  /// Opens Match Management for a match ("Match details" link on each card).
  final void Function(MatchDto match)? onOpenMatch;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: KbColors.bgDeep,
        appBar: AppBar(
          backgroundColor: const Color(0xFF07142F),
          foregroundColor: KbColors.tx,
          title: Text.rich(TextSpan(style: kbText(size: 16), children: [
            const TextSpan(text: 'Knockout progression '),
            TextSpan(text: '· Organizer', style: kbText(size: 14, color: KbColors.mu)),
          ])),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              KnockoutBracketView(api: api, tournamentId: tournamentId, organizer: true, onOpenMatch: onOpenMatch),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                child: Text(
                  'Winners advance automatically once a result is confirmed in Match Management. Nothing needs to be typed into later rounds.',
                  style: kbText(size: 12.5, color: KbColors.mu),
                ),
              ),
            ]),
          ),
        ),
      );
}
