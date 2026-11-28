import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../domain/match_models.dart';
import '../../domain/match_validators.dart';
import '../../l10n/match_strings.dart';

String formatMatchDate(BuildContext c, DateTime d) =>
    DateFormat.yMMMMd(Localizations.localeOf(c).toLanguageTag()).format(d);

String formatMatchTime(BuildContext c, TimeOfDay t) =>
    MaterialLocalizations.of(c).formatTimeOfDay(t);

String matchNumberLabel(BuildContext c, int n) =>
    '${c.ms('match')} ${MatchValidators.formatMatchNumber(n)}';

String statusLabel(BuildContext c, MatchStatus s) => c.ms(s.name);

class MatchStatusBadge extends StatelessWidget {
  const MatchStatusBadge(this.status, {super.key});
  final MatchStatus status;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (bg, fg) = switch (status) {
      MatchStatus.scheduled => (cs.secondaryContainer, cs.onSecondaryContainer),
      MatchStatus.ongoing => (cs.tertiaryContainer, cs.onTertiaryContainer),
      MatchStatus.completed => (cs.primaryContainer, cs.onPrimaryContainer),
      MatchStatus.cancelled => (cs.errorContainer, cs.onErrorContainer),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(statusLabel(context, status),
          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: fg)),
    );
  }
}

class SyncChip extends StatelessWidget {
  const SyncChip(this.state, {super.key});
  final SyncState state;

  @override
  Widget build(BuildContext context) {
    if (state == SyncState.synced) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    final failed = state != SyncState.pending;
    return Chip(
      visualDensity: VisualDensity.compact,
      avatar: Icon(failed ? Icons.error_outline : Icons.cloud_upload_outlined,
          size: 16, color: failed ? cs.error : cs.primary),
      label: Text(context.ms(failed ? 'sync_failed' : 'sync_pending')),
    );
  }
}

class TeamBlock extends StatelessWidget {
  const TeamBlock({super.key, required this.team, this.compact = false});
  final TeamLite? team;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final r = compact ? 18.0 : 28.0;
    final logo = team?.logoUrl;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      CircleAvatar(
        radius: r,
        backgroundColor: t.colorScheme.surfaceContainerHighest,
        foregroundImage: (logo != null && logo.isNotEmpty) ? NetworkImage(logo) : null,
        onForegroundImageError: (logo != null && logo.isNotEmpty) ? (_, __) {} : null,
        child: Icon(Icons.shield_outlined, size: r, color: t.colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: 6),
      Text(team?.name ?? context.ms('tbd'),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: compact ? t.textTheme.titleSmall : t.textTheme.titleMedium),
      if (!compact && (team?.location ?? '').isNotEmpty)
        Text(team!.location!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
    ]);
  }
}

class TeamsVersus extends StatelessWidget {
  const TeamsVersus({super.key, required this.match, this.compact = false});
  final MatchEntity match;
  final bool compact;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: TeamBlock(team: match.home, compact: compact)),
          Padding(
            padding: EdgeInsets.only(top: compact ? 10 : 18, left: 8, right: 8),
            child: Text(context.ms('vs'), style: Theme.of(context).textTheme.labelLarge),
          ),
          Expanded(child: TeamBlock(team: match.away, compact: compact)),
        ],
      );
}

class MatchCard extends StatelessWidget {
  const MatchCard({super.key, required this.match, required this.onTap, this.onEdit});
  final MatchEntity match;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final when = [
      if (match.scheduledDate != null) formatMatchDate(context, match.scheduledDate!),
      if (match.startTime != null) formatMatchTime(context, match.startTime!),
    ].join('  |  ');
    final r = match.result;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(matchNumberLabel(context, match.matchNumber).toUpperCase(),
                    style: t.textTheme.labelLarge),
              ),
              if (onEdit != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: context.ms('edit_match'),
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: onEdit,
                ),
              MatchStatusBadge(match.status),
            ]),
            const SizedBox(height: 8),
            TeamsVersus(match: match, compact: true),
            if (r != null) ...[
              const SizedBox(height: 8),
              Center(
                child: Text('${r.homeScore} - ${r.awayScore}',
                    style: t.textTheme.titleLarge),
              ),
            ],
            const SizedBox(height: 8),
            if (when.isNotEmpty) Text(when, style: t.textTheme.bodyMedium),
            if ((match.venueName ?? '').isNotEmpty)
              Text('${context.ms('ground_name')}: ${match.venueName}',
                  style: t.textTheme.bodySmall),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 0, crossAxisAlignment: WrapCrossAlignment.center, children: [
              if ((match.roundName ?? '').isNotEmpty)
                Text(match.roundName!, style: t.textTheme.bodySmall),
              if ((match.groupName ?? '').isNotEmpty)
                Text('${context.ms('group')}: ${match.groupName}',
                    style: t.textTheme.bodySmall),
              SyncChip(match.syncState),
            ]),
          ]),
        ),
      ),
    );
  }
}

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.error_outline, size: 40, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: Text(context.ms('try_again'))),
          ]),
        ),
      );
}

class ErrorList extends StatelessWidget {
  const ErrorList(this.messages, {super.key});
  final List<String> messages;

  @override
  Widget build(BuildContext context) {
    if (messages.isEmpty) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: cs.errorContainer, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(context.ms('invalid_match_details'),
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(color: cs.onErrorContainer)),
          for (final m in messages)
            Text('• $m', style: TextStyle(color: cs.onErrorContainer)),
        ],
      ),
    );
  }
}

Future<bool> confirmDialog(BuildContext c,
    {required String title, required String body, String? okLabel}) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(c.ms('cancel'))),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(okLabel ?? c.ms('confirm'))),
      ],
    ),
  );
  return r ?? false;
}

/// Opens the map safely. Only http/https URLs are ever launched; falls back to
/// a coordinates search link. Never throws if no map app/browser is available.
Future<bool> openMatchMap(MatchEntity m) async {
  Uri? uri;
  final url = m.mapUrl?.trim();
  if (url != null && url.isNotEmpty && MatchValidators.isSafeHttpUrl(url)) {
    uri = Uri.parse(url);
  } else if (m.latitude != null && m.longitude != null) {
    uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${m.latitude},${m.longitude}',
    });
  }
  if (uri == null) return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
