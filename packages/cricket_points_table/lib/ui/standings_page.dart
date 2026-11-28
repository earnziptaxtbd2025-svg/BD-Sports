import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_error.dart';
import '../data/database.dart';
import '../service.dart' as svc;
import 'team_sheet.dart';
import 'theme.dart';
import 'widgets.dart';

/// Standings screen for one tournament: hero, group chips, tables, flags, team details.
class StandingsPage extends StatefulWidget {
  final Db db;
  final int tournamentId;
  const StandingsPage({super.key, required this.db, required this.tournamentId});

  @override
  State<StandingsPage> createState() => _StandingsPageState();
}

class _StandingsPageState extends State<StandingsPage> {
  svc.StandingsResponse? _data;
  String? _error;
  String _active = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant StandingsPage old) {
    super.didUpdateWidget(old);
    if (old.tournamentId != widget.tournamentId) {
      _active = 'all';
      _load();
    }
  }

  void _load() {
    try {
      final d = svc.getStandings(widget.db, widget.tournamentId, null);
      setState(() {
        _data = d;
        _error = null;
      });
    } on AppError catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Could not load standings. Try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return StateBox(text: _error!, error: true, onRetry: _load);
    }
    final data = _data;
    if (data == null) return const StateBox(text: 'Loading standings…');

    final t = data.tournament;
    final grouped = data.groups.length > 1 || data.groups.first.name != null;
    final shown = data.groups
        .where((g) => _active == 'all' || '${g.id}' == _active)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Hero(t: t),
        if (grouped) _chips(data),
        if (data.message != null)
          StateBox(text: data.message!, margin: const EdgeInsets.only(top: 12)),
        for (final g in shown) _groupSection(g, t),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
          child: Text(
            '${t.qualificationSpots != null ? '● marks qualification positions set by the organizer. ' : ''}'
            'MP counts completed, tied and no-result matches. Points and NRR are calculated automatically from official results.',
            style: const TextStyle(color: AppColors.mute, fontSize: 13),
          ),
        ),
      ],
    );
  }

  Widget _chips(svc.StandingsResponse data) {
    final items = <MapEntry<String, String>>[
      const MapEntry('all', 'All groups'),
      for (final g in data.groups) MapEntry('${g.id}', g.name ?? ''),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 4),
      child: Row(
        children: [
          for (final it in items)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _Chip(
                label: it.value,
                selected: _active == it.key,
                onTap: () => setState(() => _active = it.key),
              ),
            ),
        ],
      ),
    );
  }

  Widget _groupSection(svc.GroupStandings g, svc.TournamentInfo t) {
    final flags = <Widget>[
      for (final r in g.rows)
        for (final f in r.flags)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
            child: Text('⚠ ${r.team}: $f',
                style: const TextStyle(color: AppColors.amber, fontSize: 12)),
          ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (g.name != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
            child: Text(g.name!,
                style: const TextStyle(
                    fontSize: 15,
                    color: AppColors.green,
                    fontWeight: FontWeight.w700)),
          )
        else
          const SizedBox(height: 12),
        _StandingsTable(
          rows: g.rows,
          qualificationSpots: t.qualificationSpots,
          onTapTeam: (teamId) =>
              showTeamSheet(context, widget.db, t.id, teamId),
        ),
        ...flags,
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Chip(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: selected ? AppColors.green : AppColors.card,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(
                  color: selected ? AppColors.green : AppColors.line),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? AppColors.darkGreenText : AppColors.text,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
        ),
      );
}

class _Hero extends StatelessWidget {
  final svc.TournamentInfo t;
  const _Hero({required this.t});

  @override
  Widget build(BuildContext context) {
    final banner = safeUrl(t.bannerUrl);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.line),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.card2, AppColors.card],
        ),
        boxShadow: const [BoxShadow(color: Color(0x222F8CFF), blurRadius: 22)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                height: 90,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Color(0xFF0D3B2C),
                      Color(0xFF12308F),
                      Color(0x552F8CFF)
                    ],
                    stops: [0, 0.6, 1],
                  ),
                ),
                child: banner == null
                    ? null
                    : Image.network(banner,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              ),
              Positioned(
                left: 14,
                bottom: -30,
                child: LogoBox(
                  url: t.logoUrl,
                  name: t.name,
                  size: 62,
                  circle: false,
                  radius: 16,
                  borderColor: AppColors.green,
                  borderWidth: 2,
                  fontSize: 18,
                  textColor: AppColors.green,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(88, 8, 14, 14),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.name,
                      style: const TextStyle(
                          fontSize: 20,
                          height: 1.2,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      InfoBadge(t.category,
                          border: AppColors.green, color: AppColors.green),
                      InfoBadge('${t.format} · ${t.oversPerInnings} overs',
                          border: AppColors.blue, color: AppColors.badgeBlue),
                      InfoBadge(t.status),
                      InfoBadge('${t.totalTeams} teams'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Column widths (POS, MP, W, L, A, PTS, NRR); TEAM takes the remaining space.
const double _cPos = 34, _cMp = 30, _cW = 26, _cL = 26, _cA = 26, _cPts = 34, _cNrr = 62;
const double _fixed = _cPos + _cMp + _cW + _cL + _cA + _cPts + _cNrr;

class _StandingsTable extends StatelessWidget {
  final List<svc.StandingView> rows;
  final int? qualificationSpots;
  final void Function(int teamId) onTapTeam;

  const _StandingsTable({
    required this.rows,
    required this.qualificationSpots,
    required this.onTapTeam,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
        boxShadow: const [BoxShadow(color: Color(0x1239FF88), blurRadius: 18)],
      ),
      child: LayoutBuilder(builder: (context, c) {
        final width = math.max(c.maxWidth, _fixed + 120);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Column(
              children: [
                _header(),
                for (var i = 0; i < rows.length; i++) _row(rows[i], i),
              ],
            ),
          ),
        );
      }),
    );
  }

  static const _hStyle = TextStyle(
      fontSize: 12, color: AppColors.mute, fontWeight: FontWeight.w600);

  Widget _cell(double w, Widget child) =>
      SizedBox(width: w, child: Center(child: child));

  Widget _header() => Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.line))),
        child: Row(
          children: [
            _cell(_cPos, const Text('POS', style: _hStyle)),
            const Expanded(
              child: Padding(
                padding: EdgeInsets.only(left: 4),
                child: Text('TEAM', style: _hStyle),
              ),
            ),
            _cell(_cMp, const Text('MP', style: _hStyle)),
            _cell(_cW, const Text('W', style: _hStyle)),
            _cell(_cL, const Text('L', style: _hStyle)),
            _cell(_cA, const Text('A', style: _hStyle)),
            _cell(_cPts, const Text('PTS', style: _hStyle)),
            _cell(_cNrr, const Text('NRR', style: _hStyle)),
          ],
        ),
      );

  Widget _row(svc.StandingView r, int i) {
    final spots = qualificationSpots;
    final isCutoff = spots != null && i + 1 == spots && i + 1 < rows.length;
    final isLast = i == rows.length - 1;
    final qualifies = spots != null && r.pos <= spots;
    final tint = r.pos == 1
        ? AppColors.tintGreen
        : r.pos == 2
            ? AppColors.tintBlue
            : null;
    final bar = r.pos == 1
        ? AppColors.green
        : r.pos == 2
            ? AppColors.blue
            : r.pos == 3
                ? AppColors.bronze
                : Colors.transparent;
    final nrrColor = r.nrr > 0.0005
        ? AppColors.lightBlue
        : r.nrr < -0.0005
            ? AppColors.red
            : AppColors.text;
    const body = TextStyle(fontSize: 14);

    final content = Container(
      decoration: BoxDecoration(
        color: tint,
        border: Border(left: BorderSide(color: bar, width: 3)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: _cPos - 3,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${r.pos}',
                      style: const TextStyle(
                          color: AppColors.green,
                          fontWeight: FontWeight.w700,
                          fontSize: 14)),
                  if (qualifies)
                    Container(
                      width: 7,
                      height: 7,
                      margin: const EdgeInsets.only(left: 3),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.green,
                        boxShadow: [
                          BoxShadow(color: AppColors.green, blurRadius: 6)
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 4, right: 4),
              child: Row(
                children: [
                  LogoBox(url: r.logoUrl, name: r.team, size: 26),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(r.team,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: body),
                  ),
                ],
              ),
            ),
          ),
          _cell(_cMp, Text('${r.mp}', style: body)),
          _cell(_cW, Text('${r.w}', style: body)),
          _cell(_cL, Text('${r.l}', style: body)),
          _cell(_cA, Text('${r.a}', style: body)),
          _cell(
              _cPts,
              Text('${r.pts}',
                  style: const TextStyle(
                      color: AppColors.green,
                      fontWeight: FontWeight.w700,
                      fontSize: 14))),
          _cell(_cNrr,
              Text(r.nrrDisplay, style: TextStyle(color: nrrColor, fontSize: 14))),
        ],
      ),
    );

    return Semantics(
      button: true,
      label: '${r.team}, position ${r.pos}',
      child: InkWell(
        onTap: () => onTapTeam(r.teamId),
        child: Column(
          children: [
            content,
            if (isCutoff)
              const DashedLine()
            else if (!isLast)
              const Divider(height: 1, thickness: 1, color: AppColors.rowLine),
          ],
        ),
      ),
    );
  }
}
