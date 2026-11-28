import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:bsp_knockout_core/bsp_knockout_core.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'controller.dart';
import 'format.dart';
import 'history_text.dart';
import 'theme.dart';

// Translucent colours as constants (no deprecated withOpacity).
const Color _greenFill = Color(0x2422C55E);
const Color _greenBorder = Color(0x8C22C55E);
const Color _stripe = Color(0x0922C55E);
const Color _blueGlow = Color(0x594C8DFF);
const Color _goldGlow = Color(0x47F6B93B);
const Color _rowLine = Color(0x802B4580);

/// Dashed rounded border around [child] (Flutter has no built-in dashed border).
class DashedBox extends StatelessWidget {
  const DashedBox({super.key, required this.child, this.color = KbColors.ln, this.radius = 10, this.padding = EdgeInsets.zero, this.fill});

  final Widget child;
  final Color color;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color? fill;

  @override
  Widget build(BuildContext context) => CustomPaint(
        foregroundPainter: _DashPainter(color, radius),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(radius)),
          child: child,
        ),
      );
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color, this.radius);

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final PathMetric m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + 4, m.length)), paint);
        d += 7;
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color || old.radius != radius;
}

/// Team logo with an initials fallback when the image is missing or fails to load.
class TeamLogo extends StatelessWidget {
  const TeamLogo({super.key, required this.team, this.size = 24});

  final TeamRef? team;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: KbColors.s2, shape: BoxShape.circle),
      child: Text(initials(team?.name), style: kbText(size: size * 0.38, weight: FontWeight.w700)),
    );
    final url = safeUrl(team?.logoUrl);
    if (url == null) return fallback;
    return ClipOval(
      child: Image.network(url, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.label, {this.value, this.suffix = '', this.live = false});

  final String label;
  final String? value;
  final String suffix;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final color = live ? KbColors.gr : KbColors.mu;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: KbColors.s1, borderRadius: BorderRadius.circular(999), border: Border.all(color: live ? KbColors.gr : KbColors.ln)),
      child: Text.rich(
        TextSpan(style: kbText(size: 12.5, color: color), children: [
          if (live) WidgetSpan(alignment: PlaceholderAlignment.middle, child: _Dot()),
          TextSpan(text: label),
          if (value != null) TextSpan(text: value, style: kbText(size: 12.5, weight: FontWeight.w600, color: live ? KbColors.gr : KbColors.tx)),
          if (suffix.isNotEmpty) TextSpan(text: suffix),
        ]),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) => Container(
        width: 8,
        height: 8,
        margin: const EdgeInsets.only(right: 6),
        decoration: const BoxDecoration(color: KbColors.gr, shape: BoxShape.circle, boxShadow: [BoxShadow(color: KbColors.gr, blurRadius: 8)]),
      );
}

enum _BtnKind { primary, ghost, warn }

class _Btn extends StatelessWidget {
  const _Btn(this.label, {required this.onPressed, this.kind = _BtnKind.primary});

  final String label;
  final VoidCallback? onPressed;
  final _BtnKind kind;

  @override
  Widget build(BuildContext context) {
    final bg = switch (kind) { _BtnKind.primary => KbColors.bl, _BtnKind.ghost => Colors.transparent, _BtnKind.warn => KbColors.au };
    final fg = kind == _BtnKind.ghost ? KbColors.bl : KbColors.onAccent;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 40),
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledForegroundColor: fg.withAlpha(150),
          disabledBackgroundColor: bg.withAlpha(150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: kind == _BtnKind.ghost ? const BorderSide(color: KbColors.bl) : BorderSide.none),
        ),
        child: Text(label, style: kbText(size: 14, weight: FontWeight.w600, color: fg)),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------
// Match card
// ---------------------------------------------------------------------------------------------------------------

/// One bracket match: teams, score, status, schedule, next-round reference and (organizer) actions.
class MatchCard extends StatelessWidget {
  const MatchCard({super.key, required this.match, this.organizer = false, this.busyKey, this.onAdvance, this.onOpenMatch});

  final MatchDto match;
  final bool organizer;
  final String? busyKey;
  final void Function(MatchDto match)? onAdvance;
  final void Function(MatchDto match)? onOpenMatch;

  Widget _teamRow(MatchDto m, bool sideA) {
    final t = sideA ? m.teamA : m.teamB;
    final score = sideA ? m.scoreA : m.scoreB;
    if (t == null && m.isBye) {
      return DashedBox(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: SizedBox(width: double.infinity, child: Text('BYE', textAlign: TextAlign.center, style: kbText(size: 12.5, color: KbColors.mu, letterSpacing: 1.6))),
      );
    }
    if (t == null) {
      final src = sideA ? m.sourceA : m.sourceB;
      return DashedBox(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: SizedBox(
          width: double.infinity,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Waiting for Winner', style: kbText(size: 13, color: KbColors.mu, style: FontStyle.italic)),
            if (src != null) Text('${src.kind == 'loser' ? 'Loser' : 'Winner'} of Match ${src.matchNumber}', style: kbText(size: 11.5, color: KbColors.mu)),
          ]),
        ),
      );
    }
    final win = m.winnerTeamId != null && t.id == m.winnerTeamId;
    final out = m.winnerTeamId != null && !win && !m.isBye;
    final row = Container(
      constraints: const BoxConstraints(minHeight: 38),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: win ? _greenFill : null,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: win ? _greenBorder : Colors.transparent),
      ),
      child: Row(children: [
        TeamLogo(team: t),
        const SizedBox(width: 8),
        Expanded(child: Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: kbText(size: 14))),
        if (win) Padding(padding: const EdgeInsets.only(left: 6), child: Text('✓', style: kbText(size: 13, color: KbColors.gr))),
        if (!m.isBye) Padding(padding: const EdgeInsets.only(left: 8), child: Text(score?.toString() ?? '–', style: kbText(size: 14, weight: FontWeight.w700))),
      ]),
    );
    return Semantics(label: '${t.name}${win ? ', winner' : ''}', child: out ? Opacity(opacity: 0.55, child: row) : row);
  }

  @override
  Widget build(BuildContext context) {
    final m = match;
    final foot = m.isBye ? <String>[] : [if (m.scheduledDate != null) m.scheduledDate!, if (m.scheduledTime != null) '${m.scheduledTime} BST', if (m.venue != null && m.venue!.isNotEmpty) m.venue!];
    final decided = m.decidedBy != null ? ' (${m.decidedBy == 'extra_time' ? 'a.e.t.' : m.decidedBy})' : '';
    final ongoing = m.status == 'ongoing';
    final busy = busyKey == 'm${m.id}';
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Flexible(child: Text('Match ${m.matchNumber}$decided', style: kbText(size: 12, color: KbColors.mu), overflow: TextOverflow.ellipsis)),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: m.status == 'completed' && !m.isBye ? KbColors.gr : (ongoing ? KbColors.bl : KbColors.ln)),
          ),
          child: Text(
            m.isBye ? 'Bye' : statusLabel(m.status),
            style: kbText(size: 11, color: m.status == 'completed' && !m.isBye ? KbColors.gr : (ongoing ? KbColors.bl : KbColors.mu)),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      _teamRow(m, true),
      const SizedBox(height: 4),
      _teamRow(m, false),
      if (foot.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(spacing: 10, runSpacing: 2, children: [for (final f in foot) Text(f, style: kbText(size: 11.5, color: KbColors.mu))]),
        ),
      if (m.nextMatch != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('Winner → Match ${m.nextMatch!.matchNumber} · ${m.nextMatch!.label} (slot ${m.nextMatch!.slot})', style: kbText(size: 11.2, color: KbColors.bl)),
        ),
      if (m.loserNextMatch != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('Loser → Match ${m.loserNextMatch!.matchNumber} · ${m.loserNextMatch!.label}', style: kbText(size: 11.2, color: KbColors.mu)),
        ),
      if (organizer && !m.isBye)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (m.needsAdvance) _Btn(busy ? 'Advancing…' : 'Advance winner', onPressed: busy ? null : () => onAdvance?.call(m)),
            if (onOpenMatch != null)
              TextButton(onPressed: () => onOpenMatch!(m), child: Text('Match details', style: kbText(size: 12.5, color: KbColors.bl))),
          ]),
        ),
    ]);
    final shadow = [
      const BoxShadow(color: Color(0x47000000), blurRadius: 16, offset: Offset(0, 6)),
      if (ongoing) const BoxShadow(color: _blueGlow, blurRadius: 18),
    ];
    if (m.isBye) {
      return Opacity(opacity: 0.82, child: DashedBox(color: KbColors.ln, radius: 14, fill: KbColors.s1, padding: const EdgeInsets.all(10), child: body));
    }
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: KbColors.s1, borderRadius: BorderRadius.circular(14), border: Border.all(color: ongoing ? KbColors.bl : KbColors.ln), boxShadow: shadow),
      child: body,
    );
  }
}

// ---------------------------------------------------------------------------------------------------------------
// Bracket board (round columns + connector lines)
// ---------------------------------------------------------------------------------------------------------------

enum _LinkKind { normal, won, gold }

class _Link {
  const _Link(this.from, this.to, this.kind);

  final Offset from;
  final Offset to;
  final _LinkKind kind;

  @override
  bool operator ==(Object other) => other is _Link && other.from == from && other.to == to && other.kind == kind;

  @override
  int get hashCode => Object.hash(from, to, kind);
}

bool _sameLinks(List<_Link> a, List<_Link> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

class _StripePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = _stripe;
    for (var x = 0.0; x < size.width; x += 240) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 120, size.height), p);
    }
  }

  @override
  bool shouldRepaint(_StripePainter old) => false;
}

class _LinesPainter extends CustomPainter {
  _LinesPainter(this.links);

  final List<_Link> links;

  @override
  void paint(Canvas canvas, Size size) {
    for (final l in links) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = switch (l.kind) { _LinkKind.won => KbColors.gr, _LinkKind.gold => KbColors.au, _LinkKind.normal => KbColors.ln };
      final xm = l.from.dx + (l.to.dx - l.from.dx) / 2;
      final path = Path()
        ..moveTo(l.from.dx, l.from.dy)
        ..lineTo(xm, l.from.dy)
        ..lineTo(xm, l.to.dy)
        ..lineTo(l.to.dx, l.to.dy);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_LinesPainter old) => !_sameLinks(old.links, links);
}

/// Horizontally scrollable bracket: one column per round, a Champion column and connector lines.
class BracketBoard extends StatefulWidget {
  const BracketBoard({super.key, required this.data, this.organizer = false, this.busyKey, this.onAdvance, this.onOpenMatch});

  final BracketDto data;
  final bool organizer;
  final String? busyKey;
  final void Function(MatchDto match)? onAdvance;
  final void Function(MatchDto match)? onOpenMatch;

  @override
  State<BracketBoard> createState() => _BracketBoardState();
}

class _BracketBoardState extends State<BracketBoard> {
  final ScrollController _scroll = ScrollController();
  final GlobalKey _boardKey = GlobalKey(debugLabel: 'kb-board');
  final Map<String, GlobalKey> _cardKeys = {};
  List<_Link> _links = const [];

  GlobalKey _key(String id) => _cardKeys.putIfAbsent(id, () => GlobalKey(debugLabel: 'kb-card-$id'));

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Rect? _rectOf(String id, RenderBox board) {
    final box = _cardKeys[id]?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero, ancestor: board) & box.size;
  }

  void _measure() {
    if (!mounted) return;
    final board = _boardKey.currentContext?.findRenderObject();
    if (board is! RenderBox || !board.hasSize) return;
    final links = <_Link>[];
    for (final r in widget.data.rounds) {
      for (final m in r.matches) {
        if (m.nextMatchId != null) {
          final a = _rectOf(m.id, board);
          final z = _rectOf(m.nextMatchId!, board);
          if (a != null && z != null) links.add(_Link(a.centerRight, z.centerLeft, m.advanced ? _LinkKind.won : _LinkKind.normal));
        } else if (r.isFinal) {
          final a = _rectOf(m.id, board);
          final z = _rectOf('champion', board);
          if (a != null && z != null) links.add(_Link(a.centerRight, z.centerLeft, widget.data.tournament.championDeclared ? _LinkKind.gold : _LinkKind.normal));
        }
      }
    }
    if (!_sameLinks(links, _links)) setState(() => _links = links);
  }

  Widget _column(String title, String? small, double width, List<Widget> cards) {
    final spaced = <Widget>[];
    for (var i = 0; i < cards.length; i++) {
      if (i > 0) spaced.add(const SizedBox(height: 12));
      spaced.add(cards[i]);
    }
    return SizedBox(
      width: width,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Flexible(child: Text(title, style: kbText(size: 15, weight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
            if (small != null) Text(small, style: kbText(size: 12, color: KbColors.mu)),
          ]),
        ),
        Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.spaceAround, crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced)),
      ]),
    );
  }

  Widget _championCard(TournamentDto t) {
    final c = t.champion;
    return Container(
      key: _key('champion'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: KbColors.s1, borderRadius: BorderRadius.circular(14), border: Border.all(color: KbColors.au), boxShadow: const [BoxShadow(color: _goldGlow, blurRadius: 24)]),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('🏆', style: TextStyle(fontSize: 38)),
        const SizedBox(height: 8),
        if (c != null) ...[
          TeamLogo(team: c, size: 48),
          const SizedBox(height: 6),
          Text(c.name, textAlign: TextAlign.center, style: kbText(size: 14, weight: FontWeight.w700, color: KbColors.au)),
          Text('Champion', style: kbText(size: 11.5, color: KbColors.mu)),
        ] else
          DashedBox(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: SizedBox(width: double.infinity, child: Text('Waiting for Winner', textAlign: TextAlign.center, style: kbText(size: 13, color: KbColors.mu, style: FontStyle.italic))),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    final d = widget.data;
    final narrow = MediaQuery.of(context).size.width <= 480;
    final colW = narrow ? 216.0 : 232.0;
    final gap = narrow ? 44.0 : 52.0;
    final labels = [for (final r in d.rounds) r.label, 'Champion'];
    final currentIndex = (d.tournament.currentRound ?? 1) - 1;

    final columns = <Widget>[];
    for (final r in d.rounds) {
      if (columns.isNotEmpty) columns.add(SizedBox(width: gap));
      columns.add(_column(
        r.label,
        '${r.completedMatches}/${r.totalMatches}',
        colW,
        [
          for (final m in r.matches)
            KeyedSubtree(
              key: _key(m.id),
              child: MatchCard(match: m, organizer: widget.organizer, busyKey: widget.busyKey, onAdvance: widget.onAdvance, onOpenMatch: widget.onOpenMatch),
            ),
        ],
      ));
    }
    columns.add(SizedBox(width: gap));
    columns.add(_column('Champion', null, colW, [_championCard(d.tournament)]));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(top: 12, bottom: 8),
        child: Row(children: [
          for (var i = 0; i < labels.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: OutlinedButton(
                onPressed: () {
                  if (!_scroll.hasClients) return;
                  final target = math.max(0.0, i * (colW + gap) - 8);
                  _scroll.animateTo(math.min(target, _scroll.position.maxScrollExtent), duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
                },
                style: OutlinedButton.styleFrom(
                  backgroundColor: i == currentIndex ? KbColors.s2 : KbColors.s1,
                  foregroundColor: i == currentIndex ? KbColors.tx : KbColors.mu,
                  side: BorderSide(color: i == currentIndex ? KbColors.bl : KbColors.ln),
                  shape: const StadiumBorder(),
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: Text(labels[i], style: kbText(size: 13.5, color: i == currentIndex ? KbColors.tx : KbColors.mu)),
              ),
            ),
        ]),
      ),
      SingleChildScrollView(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(bottom: 10),
        child: Stack(key: _boardKey, children: [
          Positioned.fill(child: CustomPaint(painter: _StripePainter())),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: columns)),
          ),
          Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _LinesPainter(_links)))),
        ]),
      ),
    ]);
  }
}

// ---------------------------------------------------------------------------------------------------------------
// Banners, panels, history
// ---------------------------------------------------------------------------------------------------------------

class _NoteBox extends StatelessWidget {
  const _NoteBox({required this.border, required this.child});

  final Color border;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: KbColors.s1, borderRadius: BorderRadius.circular(12), border: Border.all(color: border)),
        child: child,
      );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.children, this.warn = true});

  final String title;
  final List<Widget> children;
  final bool warn;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: KbColors.s1, borderRadius: BorderRadius.circular(14), border: Border.all(color: warn ? KbColors.au : KbColors.ln)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: kbText(size: 15, weight: FontWeight.w600)),
          const SizedBox(height: 8),
          ...children,
        ]),
      );
}

/// The complete knockout screen body: header, banners, organizer console, bracket, third place and history.
/// Place it inside a vertical scroll view (see the screens in `screens.dart`).
class KnockoutBracketView extends StatefulWidget {
  const KnockoutBracketView({
    super.key,
    required this.api,
    required this.tournamentId,
    this.organizer = false,
    this.onOpenMatch,
    this.pollInterval = const Duration(seconds: 10),
    this.live = true,
  });

  final KnockoutApi api;
  final String tournamentId;
  final bool organizer;

  /// Opens the Match Management screen of a match (organizer console only). Hide the link by leaving it null.
  final void Function(MatchDto match)? onOpenMatch;
  final Duration pollInterval;
  final bool live;

  @override
  State<KnockoutBracketView> createState() => _KnockoutBracketViewState();
}

class _KnockoutBracketViewState extends State<KnockoutBracketView> with WidgetsBindingObserver {
  late KnockoutController c;

  KnockoutController _create() => KnockoutController(
        api: widget.api,
        tournamentId: widget.tournamentId,
        organizer: widget.organizer,
        pollInterval: widget.pollInterval,
        live: widget.live,
      )..start();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    c = _create();
  }

  @override
  void didUpdateWidget(KnockoutBracketView old) {
    super.didUpdateWidget(old);
    if (old.tournamentId != widget.tournamentId || old.api != widget.api || old.organizer != widget.organizer) {
      c.dispose();
      c = _create();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => c.setForeground(state == AppLifecycleState.resumed);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    c.dispose();
    super.dispose();
  }

  Future<void> _confirmReset(ConflictDto conflict) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KbColors.s1,
        title: Text('Reset affected matches?', style: kbText(size: 17, weight: FontWeight.w600)),
        content: Text(
          'This archives and clears the results of the affected later matches so the corrected winner can advance. The old results stay in the history. Continue?',
          style: kbText(size: 14, color: KbColors.mu),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text('Cancel', style: kbText(color: KbColors.mu))),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text('Continue', style: kbText(color: KbColors.au, weight: FontWeight.w600))),
        ],
      ),
    );
    if (ok == true) await c.resolve(conflict, 'reset_downstream');
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(MediaQuery.of(context).size.width <= 480 ? 12 : 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF07142F), KbColors.bgDeep]),
      ),
      child: DefaultTextStyle(
        style: kbText(),
        child: ListenableBuilder(listenable: c, builder: (context, _) => _content(context)),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final d = c.data;
    if (d == null && c.errorMessage == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 36),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3, color: KbColors.bl)),
            SizedBox(height: 12),
            Text('Loading bracket…', style: TextStyle(color: KbColors.mu)),
          ]),
        ),
      );
    }
    if (d == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Column(children: [
          Text('Could not load the bracket', style: kbText(size: 17, weight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(c.errorMessage!, textAlign: TextAlign.center, style: kbText(color: KbColors.mu)),
          const SizedBox(height: 12),
          _Btn('Try again', onPressed: c.load),
        ]),
      );
    }
    final t = d.tournament;
    final organizer = widget.organizer;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _header(d),
      if (c.errorMessage != null)
        _NoteBox(
          border: KbColors.rd,
          child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
            Text('Update failed: ${c.errorMessage} ', style: kbText(size: 14)),
            _Btn('Retry', kind: _BtnKind.ghost, onPressed: c.load),
          ]),
        ),
      if (c.notice != null)
        _NoteBox(
          border: c.notice!.isError ? KbColors.rd : KbColors.gr,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.notice!.text, style: kbText(size: 14)),
            for (final a in c.notice!.affected) Padding(padding: const EdgeInsets.only(left: 12, top: 4), child: Text('• ${roundWord(a.roundType)} match ${a.matchNumber} is ${a.status}', style: kbText(size: 13))),
          ]),
        ),
      if (organizer) ..._consolePanels(d),
      if (t.championDeclared && t.champion != null)
        Container(
          margin: const EdgeInsets.only(top: 16, bottom: 4),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: KbColors.s1,
            border: Border.all(color: KbColors.au),
            boxShadow: const [BoxShadow(color: _goldGlow, blurRadius: 28)],
          ),
          child: Row(children: [
            const Text('🏆', style: TextStyle(fontSize: 38)),
            const SizedBox(width: 14),
            TeamLogo(team: t.champion, size: 48),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${t.champion!.name} are Champions', style: kbText(size: 18, weight: FontWeight.w600, color: KbColors.au)),
                Text('Winners of ${t.name}', style: kbText(size: 13.5, color: KbColors.mu)),
              ]),
            ),
          ]),
        ),
      ..._body(d),
      _HistoryPanel(c: c),
    ]);
  }

  Widget _header(BracketDto d) {
    final t = d.tournament;
    final logo = safeUrl(t.logoUrl);
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      logo != null
          ? ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.network(logo, width: 56, height: 56, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _tlogoFallback(t)))
          : _tlogoFallback(t),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.name, style: kbText(size: 20, weight: FontWeight.w600, height: 1.25)),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            _Chip('Status ', value: t.status),
            if (d.state == 'ready') _Chip('Teams ', value: '${t.totalTeams}', suffix: t.byes > 0 ? ' (${t.byes} bye${t.byes > 1 ? 's' : ''})' : ''),
            if (t.currentRoundLabel != null) _Chip('Round ', value: t.currentRoundLabel, live: t.progressionStatus == 'in_progress'),
            if (d.state == 'ready') _Chip('Done ', value: '${d.stats.completed}/${d.stats.totalMatches}'),
            if (d.state == 'ready') _Chip('Upcoming ', value: '${d.stats.upcoming}'),
            c.liveOn ? const _Chip('Live', live: true) : const _Chip('Auto-refresh'),
          ]),
        ]),
      ),
    ]);
  }

  Widget _tlogoFallback(TournamentDto t) => Container(
        width: 56,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: KbColors.s2, borderRadius: BorderRadius.circular(14)),
        child: Text(initials(t.name), style: kbText(size: 18, weight: FontWeight.w700, color: KbColors.au)),
      );

  List<Widget> _consolePanels(BracketDto d) {
    final all = [for (final r in d.rounds) ...r.matches, if (d.thirdPlace != null) d.thirdPlace!.match];
    final pending = all.where((m) => m.needsAdvance).toList();
    final out = <Widget>[];
    if (pending.isNotEmpty) {
      out.add(_Panel(title: 'Action required (${pending.length})', children: [
        for (final m in pending)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: _rowLine))),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Expanded(
                child: Text(
                  'Match ${m.matchNumber} · ${roundWord(m.roundType)} · ${((m.teamA?.id == m.winnerTeamId) ? m.teamA : m.teamB)?.name ?? ''} won',
                  style: kbText(size: 14),
                ),
              ),
              const SizedBox(width: 8),
              _Btn(c.busy == 'm${m.id}' ? 'Advancing…' : 'Advance winner', onPressed: c.busy == 'm${m.id}' ? null : () => c.advance(m)),
            ]),
          ),
      ]));
    }
    if (c.conflicts.isNotEmpty) {
      out.add(_Panel(title: 'Corrections needing review (${c.conflicts.length})', children: [
        for (final k in c.conflicts)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: _rowLine))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(k.reason, style: kbText(size: 14)),
              const SizedBox(height: 6),
              for (final a in k.affected)
                Padding(
                  padding: const EdgeInsets.only(left: 12, bottom: 2),
                  child: Text('• ${roundWord(a.roundType)} · match ${a.matchNumber} is ${a.status}${a.direct ? '' : ' (also affected)'}', style: kbText(size: 13, color: KbColors.mu)),
                ),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 6, children: [
                _Btn('Retry', kind: _BtnKind.ghost, onPressed: c.busy == 'c${k.id}' ? null : () => c.resolve(k, 'retry')),
                _Btn('Reset affected matches & apply', kind: _BtnKind.warn, onPressed: c.busy == 'c${k.id}' ? null : () => _confirmReset(k)),
              ]),
            ]),
          ),
      ]));
    }
    return out;
  }

  List<Widget> _body(BracketDto d) {
    final organizer = widget.organizer;
    if (d.state == 'empty') {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 12),
          child: Column(children: [
            Text('No knockout fixtures yet', style: kbText(size: 17, weight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text('The bracket appears here as soon as fixtures are generated.', textAlign: TextAlign.center, style: kbText(color: KbColors.mu)),
          ]),
        ),
      ];
    }
    if (d.state == 'not_initialized') {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 12),
          child: Column(children: [
            Text('Bracket not built yet', style: kbText(size: 17, weight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(
              organizer
                  ? 'Fixtures exist. Build the bracket so winners advance automatically (teams without a first-round match receive byes).'
                  : 'The organizer is still preparing the bracket.',
              textAlign: TextAlign.center,
              style: kbText(color: KbColors.mu),
            ),
            if (organizer) ...[
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Checkbox(value: c.thirdOpt, onChanged: (v) => c.setThirdOpt(v ?? false), activeColor: KbColors.bl, side: const BorderSide(color: KbColors.mu)),
                Text('Add a third-place match', style: kbText(size: 14)),
              ]),
              _Btn(c.busy == 'init' ? 'Building…' : 'Build bracket', onPressed: c.busy == 'init' ? null : c.initialize),
            ],
          ]),
        ),
      ];
    }
    final tp = d.thirdPlace;
    return [
      BracketBoard(data: d, organizer: organizer, busyKey: c.busy, onAdvance: c.advance, onOpenMatch: widget.onOpenMatch),
      if (tp != null)
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 232),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Third-place play-off', style: kbText(size: 15, weight: FontWeight.w600)),
              const SizedBox(height: 8),
              MatchCard(match: tp.match, organizer: organizer, busyKey: c.busy, onAdvance: c.advance, onOpenMatch: widget.onOpenMatch),
              if (tp.thirdPlaceTeam != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Third place: ${tp.thirdPlaceTeam!.name}', style: kbText(size: 11.2, color: KbColors.bl))),
            ]),
          ),
        ),
    ];
  }
}

class _HistoryPanel extends StatelessWidget {
  const _HistoryPanel({required this.c});

  final KnockoutController c;

  @override
  Widget build(BuildContext context) {
    final h = c.history;
    final children = <Widget>[];
    if (c.historyOpen) {
      if (h == null) {
        children.add(Padding(padding: const EdgeInsets.all(8), child: Text('Loading…', style: kbText(size: 13, color: KbColors.mu))));
      } else if (h.entries.isEmpty) {
        children.add(Padding(padding: const EdgeInsets.all(8), child: Text(h.failed ? 'History could not be loaded.' : 'No progression yet.', style: kbText(size: 14, color: KbColors.mu))));
      } else {
        for (final e in h.entries) {
          children.add(Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: _rowLine))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(fmtTime(e.createdAt), style: kbText(size: 11.5, color: KbColors.mu)),
              Text(describeHistory(e), style: kbText(size: 13.5, color: e.action == 'RESULT_RESET' ? KbColors.au : KbColors.tx)),
            ]),
          ));
        }
        if (h.nextBefore != null) {
          children.add(Padding(padding: const EdgeInsets.only(top: 8), child: Align(alignment: Alignment.centerLeft, child: _Btn('Load older', kind: _BtnKind.ghost, onPressed: () => c.loadHistory(more: true)))));
        }
      }
    }
    return Container(
      margin: const EdgeInsets.only(top: 14),
      decoration: BoxDecoration(border: Border.all(color: KbColors.ln), borderRadius: BorderRadius.circular(14), color: KbColors.s1),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: c.historyOpen,
          onExpansionChanged: c.setHistoryOpen,
          iconColor: KbColors.mu,
          collapsedIconColor: KbColors.mu,
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          title: Text('Progression history', style: kbText(size: 14.5, weight: FontWeight.w600)),
          children: children,
        ),
      ),
    );
  }
}
