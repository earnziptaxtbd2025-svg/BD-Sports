/// Independent reference implementation of the Phase 1A points-table rules.
/// Purpose: an ORACLE to verify what the app shows. Points values are
/// parameters (assumptions): football default 3/1/0, cricket default 2/1/1/0.
/// Adjust to the rules your app actually implements. Do not ship in the app.

// ------------------------------ FOOTBALL ------------------------------
class FootballResult {
  final String home;
  final String away;
  final int homeGoals;
  final int awayGoals;
  const FootballResult(this.home, this.away, this.homeGoals, this.awayGoals);
}

class FootballRow {
  final String team;
  int played = 0, won = 0, drawn = 0, lost = 0;
  int goalsFor = 0, goalsAgainst = 0, points = 0;
  FootballRow(this.team);
  int get goalDifference => goalsFor - goalsAgainst;
  double get winPercentage => played == 0 ? 0 : won / played * 100;
}

/// Sort: points, goal difference, goals for, team name.
/// (Adjust the comparator if the app uses another tie-break such as head-to-head.)
List<FootballRow> buildFootballTable(
  List<String> teams,
  List<FootballResult> results, {
  int winPoints = 3,
  int drawPoints = 1,
  int lossPoints = 0,
}) {
  final rows = <String, FootballRow>{for (final t in teams) t: FootballRow(t)};
  if (rows.length != teams.length) {
    throw ArgumentError('Duplicate team names');
  }
  for (final r in results) {
    final h = rows[r.home];
    final a = rows[r.away];
    if (h == null || a == null) {
      throw ArgumentError('Unknown team in result: ${r.home} vs ${r.away}');
    }
    if (r.home == r.away) {
      throw ArgumentError('A team cannot play itself: ${r.home}');
    }
    if (r.homeGoals < 0 || r.awayGoals < 0) {
      throw ArgumentError('Goals cannot be negative');
    }
    h.played++;
    a.played++;
    h.goalsFor += r.homeGoals;
    h.goalsAgainst += r.awayGoals;
    a.goalsFor += r.awayGoals;
    a.goalsAgainst += r.homeGoals;
    if (r.homeGoals > r.awayGoals) {
      h.won++;
      a.lost++;
      h.points += winPoints;
      a.points += lossPoints;
    } else if (r.homeGoals < r.awayGoals) {
      a.won++;
      h.lost++;
      a.points += winPoints;
      h.points += lossPoints;
    } else {
      h.drawn++;
      a.drawn++;
      h.points += drawPoints;
      a.points += drawPoints;
    }
  }
  final list = rows.values.toList();
  list.sort((x, y) {
    var c = y.points.compareTo(x.points);
    if (c != 0) return c;
    c = y.goalDifference.compareTo(x.goalDifference);
    if (c != 0) return c;
    c = y.goalsFor.compareTo(x.goalsFor);
    if (c != 0) return c;
    return x.team.compareTo(y.team);
  });
  return list;
}

// ------------------------------ CRICKET ------------------------------
enum CricketOutcome { teamAWon, teamBWon, tie, noResult }

/// Converts cricket notation to balls: "19.3" -> 117. The digit after the dot
/// must be 0-5.
int oversToBalls(String overs) {
  final parts = overs.trim().split('.');
  if (parts.isEmpty || parts.length > 2) {
    throw FormatException('Invalid overs: $overs');
  }
  final o = int.parse(parts[0]);
  final b = parts.length == 2 ? int.parse(parts[1]) : 0;
  if (o < 0 || b < 0 || b > 5) {
    throw ArgumentError('Invalid overs: $overs (balls must be 0-5)');
  }
  return o * 6 + b;
}

class CricketMatch {
  final String teamA;
  final String teamB;
  final int runsA;
  final int ballsFacedA; // if A was all out, pass the FULL quota of balls (standard NRR rule)
  final int runsB;
  final int ballsFacedB; // same rule for B
  final CricketOutcome outcome;
  const CricketMatch({
    required this.teamA,
    required this.teamB,
    this.runsA = 0,
    this.ballsFacedA = 0,
    this.runsB = 0,
    this.ballsFacedB = 0,
    required this.outcome,
  });
}

class CricketRow {
  final String team;
  int played = 0, won = 0, lost = 0, tied = 0, noResult = 0, points = 0;
  int runsFor = 0, ballsFaced = 0, runsAgainst = 0, ballsBowled = 0;
  CricketRow(this.team);

  /// NRR = runs scored / overs faced - runs conceded / overs bowled.
  double get netRunRate {
    if (ballsFaced == 0 || ballsBowled == 0) return 0;
    return runsFor / (ballsFaced / 6) - runsAgainst / (ballsBowled / 6);
  }
}

List<CricketRow> buildCricketTable(
  List<String> teams,
  List<CricketMatch> matches, {
  int winPoints = 2,
  int tiePoints = 1,
  int noResultPoints = 1,
  int lossPoints = 0,
}) {
  final rows = <String, CricketRow>{for (final t in teams) t: CricketRow(t)};
  if (rows.length != teams.length) throw ArgumentError('Duplicate team names');
  for (final m in matches) {
    final a = rows[m.teamA];
    final b = rows[m.teamB];
    if (a == null || b == null) {
      throw ArgumentError('Unknown team: ${m.teamA} vs ${m.teamB}');
    }
    if (m.teamA == m.teamB) throw ArgumentError('A team cannot play itself');
    if (m.runsA < 0 || m.runsB < 0 || m.ballsFacedA < 0 || m.ballsFacedB < 0) {
      throw ArgumentError('Runs/balls cannot be negative');
    }
    a.played++;
    b.played++;
    if (m.outcome == CricketOutcome.noResult) {
      a.noResult++;
      b.noResult++;
      a.points += noResultPoints;
      b.points += noResultPoints;
      continue; // excluded from NRR
    }
    if (m.outcome == CricketOutcome.tie) {
      a.tied++;
      b.tied++;
      a.points += tiePoints;
      b.points += tiePoints;
    } else if (m.outcome == CricketOutcome.teamAWon) {
      a.won++;
      b.lost++;
      a.points += winPoints;
      b.points += lossPoints;
    } else {
      b.won++;
      a.lost++;
      b.points += winPoints;
      a.points += lossPoints;
    }
    a.runsFor += m.runsA;
    a.ballsFaced += m.ballsFacedA;
    a.runsAgainst += m.runsB;
    a.ballsBowled += m.ballsFacedB;
    b.runsFor += m.runsB;
    b.ballsFaced += m.ballsFacedB;
    b.runsAgainst += m.runsA;
    b.ballsBowled += m.ballsFacedA;
  }
  final list = rows.values.toList();
  list.sort((x, y) {
    var c = y.points.compareTo(x.points);
    if (c != 0) return c;
    c = y.netRunRate.compareTo(x.netRunRate);
    if (c != 0) return c;
    c = y.won.compareTo(x.won);
    if (c != 0) return c;
    return x.team.compareTo(y.team);
  });
  return list;
}
