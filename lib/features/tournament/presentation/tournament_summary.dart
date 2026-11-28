import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/tournament/tournament.dart';
import '../../../core/tournament/tournament_enums.dart';
import '../../../core/widgets/app_badge.dart';
import '../../../core/widgets/glass_card.dart';

/// Badge colour for a status.
AppBadgeTone statusTone(TournamentStatus status) {
  switch (status) {
    case TournamentStatus.draft:
      return AppBadgeTone.neutral;
    case TournamentStatus.pendingApproval:
      return AppBadgeTone.warning;
    case TournamentStatus.published:
    case TournamentStatus.registrationOpen:
    case TournamentStatus.ongoing:
      return AppBadgeTone.success;
    case TournamentStatus.registrationClosed:
    case TournamentStatus.completed:
      return AppBadgeTone.info;
    case TournamentStatus.cancelled:
      return AppBadgeTone.danger;
  }
}

/// Everything about one tournament, laid out for reading. Used by the last step of
/// Create Tournament (to check before sending) and by the tournament page.
class TournamentSummaryView extends StatelessWidget {
  const TournamentSummaryView({
    super.key,
    required this.tournament,
    this.poster,
    this.groundPhoto,
    this.prizePhoto,
  });

  final Tournament tournament;
  final Uint8List? poster;
  final Uint8List? groundPhoto;
  final Uint8List? prizePhoto;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final t = context.appText;
    final formats = s.formats;
    final Tournament x = tournament;
    final Uint8List? cover = poster;

    final String placeText = <String>[
      if (x.ground.name.trim().isNotEmpty) x.ground.name.trim(),
      if (x.area != null) x.area!.summary(s.language),
    ].join(', ');

    final String matchText = x.isCricket && x.cricketFormat != null
        ? s.tnCricketLine(x.cricketFormat!.label, x.overs ?? x.cricketFormat!.defaultOvers)
        : (x.matchMinutes == null ? '' : s.tcMinutes(x.matchMinutes!));

    final String entryTitle = x.entryMode == TeamEntryMode.captainOnly
        ? s.tcEntryCaptainTitle
        : s.tcEntrySquadTitle;
    final String entryText = x.entryMode == TeamEntryMode.captainOnly
        ? entryTitle
        : '$entryTitle (${s.tnSquadSize(x.minPlayers, x.maxPlayers)})';

    final List<(IconData, String, String)> rows = <(IconData, String, String)>[
      (Icons.calendar_month_outlined, s.tnDates, formats.dateRange(x.startDate, x.endDate)),
      if (x.registrationDeadline != null)
        (Icons.event_available_outlined, s.tnRegisterBy, formats.date(x.registrationDeadline!)),
      if (placeText.isNotEmpty) (Icons.location_on_outlined, s.tnPlace, placeText),
      (Icons.groups_outlined, s.tnTeams, s.tnTeamsCount(x.maxTeams)),
      (Icons.account_tree_outlined, s.tcFormat, s.tcFormatName(x.format)),
      if (matchText.isNotEmpty) (Icons.timer_outlined, s.tnMatches, matchText),
      if (x.minAge != null || x.maxAge != null)
        (Icons.cake_outlined, s.tcAgeTitle, s.tnAgeRange(x.minAge, x.maxAge)),
      (Icons.how_to_reg_outlined, s.tnRegistration, entryText),
      (Icons.payments_outlined, s.tnFee, x.isFree ? s.tnFree : formats.money(x.entryFee)),
      (
        Icons.person_outline,
        s.tnOrganizedBy,
        x.organizationName.isEmpty
            ? x.organizerName
            : '${x.organizerName}, ${x.organizationName}',
      ),
      (Icons.phone_outlined, s.tnContact, formats.digits(x.contactPhone)),
    ];

    final List<(String, String)> prizes = <(String, String)>[
      if (x.championPrize != null) (s.tcPrizeChampion, formats.money(x.championPrize!)),
      if (x.runnerUpPrize != null) (s.tcPrizeRunnerUp, formats.money(x.runnerUpPrize!)),
      if (x.thirdPrize != null) (s.tcPrizeThird, formats.money(x.thirdPrize!)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        GlassCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (cover != null)
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadius.lg),
                  ),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.memory(cover, fit: BoxFit.cover, gaplessPlayback: true),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(x.name, style: t.title),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: <Widget>[
                        AppBadge(
                          label: x.isCricket ? s.tcCricket : s.tcFootball,
                          tone: AppBadgeTone.blue,
                          icon: x.isCricket ? Icons.sports_cricket : Icons.sports_soccer,
                        ),
                        AppBadge(
                          label: s.tnStatus(x.status),
                          tone: statusTone(x.status),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        GlassCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            children: <Widget>[
              for (int i = 0; i < rows.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: AppSpacing.md),
                _InfoRow(icon: rows[i].$1, label: rows[i].$2, value: rows[i].$3),
              ],
            ],
          ),
        ),
        if (prizes.isNotEmpty ||
            x.awards.isNotEmpty ||
            x.prizeNote.isNotEmpty ||
            prizePhoto != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          GlassCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.emoji_events, color: p.goldText, size: 22),
                    const SizedBox(width: AppSpacing.sm),
                    Text(s.tnPrizes, style: t.heading),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final (String, String) prize in prizes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                    child: Row(
                      children: <Widget>[
                        Expanded(child: Text(prize.$1, style: t.body)),
                        Text(prize.$2, style: t.body.copyWith(color: p.goldText)),
                      ],
                    ),
                  ),
                if (x.awards.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: <Widget>[
                      for (final TournamentAward award
                          in TournamentAward.forSport(x.sport))
                        if (x.awards.contains(award))
                          AppBadge(label: s.tcAward(award), tone: AppBadgeTone.warning),
                    ],
                  ),
                ],
                if (x.prizeNote.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Text(x.prizeNote, style: t.caption),
                ],
                if (prizePhoto != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  _Picture(bytes: prizePhoto!),
                ],
              ],
            ),
          ),
        ],
        if (x.description.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          _TextCard(icon: Icons.info_outline, title: s.tnAbout, body: x.description),
        ],
        if (x.rules.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          _TextCard(icon: Icons.rule, title: s.tcRules, body: x.rules),
        ],
        if (groundPhoto != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          GlassCard(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(Icons.stadium_outlined, color: p.accent, size: 22),
                    const SizedBox(width: AppSpacing.sm),
                    Text(s.tcGroundTitle, style: t.heading),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                _Picture(bytes: groundPhoto!),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = context.palette;
    final AppText t = context.appText;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, color: p.accent, size: 22),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(label, style: t.caption),
              Text(value, style: t.body),
            ],
          ),
        ),
      ],
    );
  }
}

class _TextCard extends StatelessWidget {
  const _TextCard({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = context.palette;
    final AppText t = context.appText;

    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, color: p.accent, size: 22),
              const SizedBox(width: AppSpacing.sm),
              Text(title, style: t.heading),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(body, style: t.body),
        ],
      ),
    );
  }
}

class _Picture extends StatelessWidget {
  const _Picture({required this.bytes});

  final Uint8List bytes;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: AppRadius.mdAll,
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true),
      ),
    );
  }
}
