// NRR = (runs scored / overs faced) - (runs conceded / overs bowled), using exact ball counts.
// No intermediate rounding: overs = balls / ballsPerOver, kept as an exact ratio.
double nrrFromTotals({
  required int runsScored,
  required int ballsFaced,
  required int runsConceded,
  required int ballsBowled,
  int ballsPerOver = 6,
}) {
  if (ballsFaced == 0 || ballsBowled == 0) return 0; // no contributing matches
  return (runsScored * ballsPerOver) / ballsFaced -
      (runsConceded * ballsPerOver) / ballsBowled;
}

/// Round only for display. Always 3 decimals, explicit sign, never "-0.000".
String formatNrr(double n) {
  if (!n.isFinite) return '0.000';
  final s = n.toStringAsFixed(3);
  if (double.parse(s) == 0) return '0.000';
  return n > 0 ? '+$s' : s;
}

class InningsInput {
  final int inningsNo;
  final int? battingTeamId;
  final int? runs;
  final int? wickets;
  final int? legalBalls;
  final bool allOutDeclared;

  const InningsInput({
    required this.inningsNo,
    this.battingTeamId,
    this.runs,
    this.wickets,
    this.legalBalls,
    this.allOutDeclared = false,
  });
}

class MatchInput {
  final int id;
  final int teamAId;
  final int teamBId;
  final String? resultType;
  final bool dlsApplied;
  final int? officialWinnerTeamId;
  final int oversAllotted;
  final int ballsPerOver;
  final List<InningsInput> innings;

  const MatchInput({
    required this.id,
    required this.teamAId,
    required this.teamBId,
    required this.resultType,
    this.dlsApplied = false,
    this.officialWinnerTeamId,
    required this.oversAllotted,
    this.ballsPerOver = 6,
    this.innings = const [],
  });
}

class NrrContribution {
  final int rs; // runs scored
  final int bf; // balls faced
  final int rc; // runs conceded
  final int bb; // balls bowled
  const NrrContribution(
      {required this.rs, required this.bf, required this.rc, required this.bb});
}

class MatchEvaluation {
  final int matchId;
  final int teamAId;
  final int teamBId;
  final List<String> errors;
  final String? flag;
  final Map<int, NrrContribution>? nrr;
  final String? outcome; // win | tie | abandoned | no_result
  final int? winnerId;

  const MatchEvaluation({
    required this.matchId,
    required this.teamAId,
    required this.teamBId,
    this.errors = const [],
    this.flag,
    this.nrr,
    this.outcome,
    this.winnerId,
  });
}

/// Validate a finished match and derive its outcome + per-team NRR contribution.
/// Never fabricates data: any invalid scorecard returns errors and no nrr.
MatchEvaluation evaluateMatch(MatchInput m) {
  final a = m.teamAId, b = m.teamBId;

  MatchEvaluation result({
    List<String> errors = const [],
    String? flag,
    Map<int, NrrContribution>? nrr,
    String? outcome,
    int? winnerId,
  }) =>
      MatchEvaluation(
        matchId: m.id,
        teamAId: a,
        teamBId: b,
        errors: errors,
        flag: flag,
        nrr: nrr,
        outcome: outcome,
        winnerId: winnerId,
      );

  if (m.resultType == 'abandoned' || m.resultType == 'no_result') {
    return result(outcome: m.resultType);
  }
  if (m.resultType != 'completed') {
    return result(errors: ['Unsupported result type "${m.resultType}"']);
  }

  if (m.dlsApplied) {
    if (m.officialWinnerTeamId != a && m.officialWinnerTeamId != b) {
      return result(errors: [
        'DLS-affected result requires the official winner (one of the two teams)'
      ]);
    }
    return result(
      outcome: 'win',
      winnerId: m.officialWinnerTeamId,
      flag:
          'Match #${m.id} is DLS-affected: result counted, runs/overs excluded from NRR (DLS not calculated in this step)',
    );
  }

  final bpo = m.ballsPerOver;
  final quota = m.oversAllotted * bpo;
  final inn = [...m.innings]..sort((x, y) => x.inningsNo.compareTo(y.inningsNo));
  final errors = <String>[];

  if (inn.length != 2 || inn[0].inningsNo != 1 || inn[1].inningsNo != 2) {
    return result(
        errors: ['Exactly two innings (numbered 1 and 2) are required']);
  }
  final bats = inn.map((i) => i.battingTeamId).toSet();
  if (bats.length != 2 || !bats.contains(a) || !bats.contains(b)) {
    return result(errors: [
      'Innings batting teams must be the two participating teams, one each'
    ]);
  }
  for (final i in inn) {
    final runs = i.runs, wk = i.wickets, lb = i.legalBalls;
    if (runs == null || runs < 0) {
      errors.add('Innings ${i.inningsNo}: invalid runs');
    }
    if (wk == null || wk < 0 || wk > 10) {
      errors.add('Innings ${i.inningsNo}: wickets must be 0-10');
    }
    if (lb == null || lb < 0 || lb > quota) {
      errors.add(
          'Innings ${i.inningsNo}: legal balls must be 0-$quota for a ${m.oversAllotted}-over match');
    }
    if (i.allOutDeclared && wk != 10) {
      errors.add(
          'Innings ${i.inningsNo}: marked all out but wickets is $wk');
    }
  }
  if (errors.isNotEmpty) return result(errors: errors);

  final i1 = inn[0], i2 = inn[1];
  final allOut = [i1.wickets == 10, i2.wickets == 10];
  if (!allOut[0] && i1.legalBalls != quota) {
    errors.add(
        'Innings 1 ended before the allotted overs without being all out (declarations/reduced overs are not supported)');
  }
  if (i2.runs! > i1.runs!) {
    if (allOut[1]) {
      errors.add('Innings 2 passed the target but is recorded as all out');
    }
  } else if (!allOut[1] && i2.legalBalls != quota) {
    errors.add(
        'Innings 2 ended early without being all out and without passing the target');
  }
  if (errors.isNotEmpty) return result(errors: errors);

  // All out => full quota; successful chase => actual balls; otherwise quota is already the actual count.
  final eff = <int>[
    for (var k = 0; k < 2; k++) allOut[k] ? quota : inn[k].legalBalls!,
  ];
  final nrr = <int, NrrContribution>{};
  for (var k = 0; k < 2; k++) {
    nrr[inn[k].battingTeamId!] = NrrContribution(
      rs: inn[k].runs!,
      bf: eff[k],
      rc: inn[1 - k].runs!,
      bb: eff[1 - k],
    );
  }
  if (i1.runs == i2.runs) {
    return result(nrr: nrr, outcome: 'tie');
  }
  final winner = i1.runs! > i2.runs! ? i1.battingTeamId : i2.battingTeamId;
  return result(nrr: nrr, outcome: 'win', winnerId: winner);
}
