import 'package:flutter/material.dart';

import '../core/app_error.dart';
import '../data/database.dart';
import '../service.dart' as svc;
import 'theme.dart';
import 'widgets.dart';

/// Bottom sheet with one team's stats and match history (replaces the #sheet dialog of the HTML page).
Future<void> showTeamSheet(
    BuildContext context, Db db, int tournamentId, int teamId) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.card,
    constraints: const BoxConstraints(maxWidth: 760),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      side: BorderSide(color: AppColors.blue),
    ),
    builder: (_) =>
        _TeamSheet(db: db, tournamentId: tournamentId, teamId: teamId),
  );
}

class _TeamSheet extends StatelessWidget {
  final Db db;
  final int tournamentId;
  final int teamId;
  const _TeamSheet(
      {required this.db, required this.tournamentId, required this.teamId});

  @override
  Widget build(BuildContext context) {
    svc.TeamDetail? d;
    String? error;
    try {
      d = svc.getTeamDetail(db, tournamentId, teamId);
    } on AppError catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Could not load standings. Try again.';
    }

    final maxH = MediaQuery.of(context).size.height * 0.85;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxH),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.text,
                    side: const BorderSide(color: AppColors.line),
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Close'),
                ),
              ),
              if (error != null)
                StateBox(text: error, error: true)
              else
                ..._content(d!),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(svc.TeamDetail d) {
    final r = d.team;
    final stats = <MapEntry<String, String>>[
      MapEntry('MP', '${r.mp}'),
      MapEntry('Won', '${r.w}'),
      MapEntry('Lost', '${r.l}'),
      MapEntry('Tied', '${r.t}'),
      MapEntry('Abandoned', '${r.a}'),
      MapEntry('Points', '${r.pts}'),
      MapEntry('NRR', r.nrrDisplay),
    ];
    return [
      Row(
        children: [
          LogoBox(url: r.logoUrl, name: r.team, size: 26),
          const SizedBox(width: 7),
          Expanded(
            child: Text(r.team,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      const SizedBox(height: 14),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final s in stats)
            Container(
              width: 92,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.line),
              ),
              child: Column(
                children: [
                  Text(s.value,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                  Text(s.key,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.mute)),
                ],
              ),
            ),
        ],
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(0, 18, 4, 8),
        child: Text('Match history',
            style: TextStyle(
                fontSize: 15,
                color: AppColors.green,
                fontWeight: FontWeight.w700)),
      ),
      if (d.history.isEmpty)
        const StateBox(text: 'No completed matches for this team yet.')
      else
        _history(d.history),
    ];
  }

  Widget _history(List<svc.HistoryEntry> history) {
    const head = TextStyle(
        fontSize: 12, color: AppColors.mute, fontWeight: FontWeight.w600);
    Widget pad(Widget c) =>
        Padding(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4), child: c);
    Color resColor(String r) => r == 'W'
        ? AppColors.green
        : r == 'L'
            ? AppColors.red
            : AppColors.amber;
    return Table(
      columnWidths: const {
        0: FlexColumnWidth(2),
        1: FixedColumnWidth(60),
        2: FlexColumnWidth(3),
      },
      border: const TableBorder(
          horizontalInside: BorderSide(color: AppColors.rowLine)),
      children: [
        TableRow(
          decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.line))),
          children: [
            pad(const Text('vs', style: head)),
            pad(const Text('Result', style: head)),
            pad(const Text('Score', style: head)),
          ],
        ),
        for (final h in history)
          TableRow(
            children: [
              pad(Text(h.opponent, style: const TextStyle(fontSize: 14))),
              pad(Text(h.result,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: resColor(h.result)))),
              pad(Text(
                  h.own != null ? '${h.own} · ${h.opposition}' : '—',
                  style: const TextStyle(fontSize: 14))),
            ],
          ),
      ],
    );
  }
}
