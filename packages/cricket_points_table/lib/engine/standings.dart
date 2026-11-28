import 'nrr.dart';
import 'points.dart';

const double _eps = 1e-9;

class TeamRef {
  final int id;
  final String name;
  final String? logoUrl;
  const TeamRef({required this.id, required this.name, this.logoUrl});
}

class StandingRow {
  final int teamId;
  final String team;
  final String? logoUrl;
  int w = 0, l = 0, t = 0, a = 0;
  int rs = 0, bf = 0, rc = 0, bb = 0;
  final List<String> flags = [];
  int mp = 0;
  int pts = 0;
  double nrr = 0;
  String nrrDisplay = '0.000';
  int pos = 0;

  StandingRow({required this.teamId, required this.team, this.logoUrl});
}

/// Pure function: registered teams + evaluated matches -> ranked rows.
List<StandingRow> computeStandings({
  required List<TeamRef> teams,
  required List<MatchEvaluation> matches,
  required PointsRules rules,
  List<String> tiebreaks = const [],
  int ballsPerOver = 6,
}) {
  final s = <int, StandingRow>{
    for (final t in teams)
      t.id: StandingRow(teamId: t.id, team: t.name, logoUrl: t.logoUrl),
  };
  final seen = <int>{}; // a match can never be counted twice
  for (final m in matches) {
    if (!seen.add(m.matchId)) continue;
    final a = s[m.teamAId], b = s[m.teamBId];
    if (a == null || b == null) {
      for (final x in [a, b]) {
        x?.flags.add(
            'Match #${m.matchId} excluded: opponent is not registered in this group');
      }
      continue;
    }
    if (m.errors.isNotEmpty) {
      for (final x in [a, b]) {
        x.flags.add('Match #${m.matchId} excluded: ${m.errors.join('; ')}');
      }
      continue;
    }
    if (m.outcome == 'win') {
      final win = m.winnerId == m.teamAId ? a : b;
      final lose = m.winnerId == m.teamAId ? b : a;
      win.w++;
      lose.l++;
    } else if (m.outcome == 'tie') {
      a.t++;
      b.t++;
    } else {
      a.a++; // abandoned / no_result
      b.a++;
    }
    if (m.flag != null) {
      for (final x in [a, b]) {
        x.flags.add(m.flag!);
      }
    }
    final contrib = m.nrr;
    if (contrib != null) {
      contrib.forEach((teamId, v) {
        final row = s[teamId]!;
        row.rs += v.rs;
        row.bf += v.bf;
        row.rc += v.rc;
        row.bb += v.bb;
      });
    }
  }

  final rows = s.values.toList();
  for (final r in rows) {
    r.nrr = nrrFromTotals(
      runsScored: r.rs,
      ballsFaced: r.bf,
      runsConceded: r.rc,
      ballsBowled: r.bb,
      ballsPerOver: ballsPerOver,
    );
    r.nrrDisplay = formatNrr(r.nrr);
    r.mp = r.w + r.l + r.t + r.a;
    r.pts = calcPoints(w: r.w, l: r.l, a: r.a, t: r.t, rules: rules);
  }

  int cmp(StandingRow x, StandingRow y) {
    if (y.pts != x.pts) return y.pts - x.pts;
    if ((y.nrr - x.nrr).abs() > _eps) return y.nrr > x.nrr ? 1 : -1;
    for (final rule in tiebreaks) {
      if (rule == 'wins' && y.w != x.w) return y.w - x.w;
    }
    return 0;
  }

  rows.sort((x, y) {
    final c = cmp(x, y);
    if (c != 0) return c;
    final n = x.team.compareTo(y.team);
    return n != 0 ? n : x.teamId.compareTo(y.teamId);
  });
  for (var i = 0; i < rows.length; i++) {
    rows[i].pos =
        i > 0 && cmp(rows[i - 1], rows[i]) == 0 ? rows[i - 1].pos : i + 1;
  }
  return rows;
}
