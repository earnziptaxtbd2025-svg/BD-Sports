import 'package:bsp_knockout_server/bsp_knockout_server.dart';
import 'package:test/test.dart';

const Actor org = Actor(id: '10', role: 'organizer');
const Actor otherOrg = Actor(id: '99', role: 'organizer');
const Actor admin = Actor(id: '1', role: 'admin');
const Actor official = Actor(id: '55', role: 'user');
const Actor stranger = Actor(id: '77', role: 'user');

/// Tournament "1" (organizer 10, official 55) with [n] registered teams ("1".."n") and the first-round fixtures a
/// Step 1.8 generator would have produced: only real pairs - teams that get a bye only exist as registrations.
MemoryKnockoutRepo seed(int n) {
  final size = bracketSize(n);
  final slots = size ~/ 2;
  final real = n - slots;
  final st = MemoryState();
  st.tournaments['1'] = TournamentRow(id: '1', name: 'Cup', organizerId: '10', officialIds: ['55']);
  for (var i = 1; i <= n; i++) {
    st.teams['$i'] = TeamRef(id: '$i', name: 'Team $i');
  }
  st.registrations['1'] = [for (var i = 1; i <= n; i++) '$i'];
  for (var k = 0; k < real; k++) {
    final id = '${k + 1}';
    st.matches[id] = MatchRow(id: id, tournamentId: '1', matchNumber: k + 1, teamAId: '${2 * k + 1}', teamBId: '${2 * k + 2}');
  }
  return MemoryKnockoutRepo(st);
}

/// Finds a bracket match by round and position.
MatchRow at(MemoryKnockoutRepo repo, int round, int pos) =>
    repo.snapshot().matches.values.firstWhere((m) => m.roundNumber == round && m.bracketPosition == pos && m.roundType != 'THIRD_PLACE');

MatchRow thirdPlaceMatch(MemoryKnockoutRepo repo) => repo.snapshot().matches.values.firstWhere((m) => m.roundType == 'THIRD_PLACE');

/// Simulates Match Management (Step 1.9): stores a confirmed result and bumps the result version.
void setResult(MemoryKnockoutRepo repo, String matchId, String winnerId, {int? scoreA, int? scoreB, String? decidedBy}) {
  repo.patchMatch(matchId, (m) {
    final aWins = m.teamAId == winnerId;
    m.status = MatchStatus.completed;
    m.resultStatus = ResultStatus.confirmed;
    m.winnerTeamId = winnerId;
    m.scoreA = scoreA ?? (aWins ? 2 : 1);
    m.scoreB = scoreB ?? (aWins ? 1 : 2);
    m.decidedBy = decidedBy;
    m.resultVersion = m.resultVersion + 1;
  });
}

/// setResult + reconcile, as the Step 1.9 hook would do.
Future<ReconcileResult> finish(KnockoutService svc, MemoryKnockoutRepo repo, MatchRow m, String winnerId, {Actor actor = org}) {
  setResult(repo, m.id, winnerId);
  return svc.reconcileMatch(tournamentId: '1', matchId: m.id, actor: actor);
}

Matcher knockoutError(String code) => throwsA(isA<KnockoutError>().having((e) => e.code, 'code', code));
