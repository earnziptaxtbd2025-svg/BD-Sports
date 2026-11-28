// DEMO ONLY: fills the in-memory database so the UI can be previewed.
// Port of scripts/seed-demo.js. Disable with: flutter build apk --dart-define=DEMO=false
import 'data/database.dart';
import 'data/models.dart';
import 'data/setup.dart' as s;
import 'service.dart' as svc;

/// Returns the demo tournament id.
int seedDemo(Db db) {
  final orgId = s.createUser(db,
      name: 'Demo Organizer', role: 'organizer', token: 'demo-organizer-token');
  final org = Actor(id: orgId, name: 'Demo Organizer', role: 'organizer');
  final tid = s.createTournament(db,
      name: 'Demo T20 League',
      format: 'T20',
      overs: 20,
      status: 'ongoing',
      organizerId: orgId,
      qualificationSpots: 2);
  final gA = s.createGroup(db, tid, 'Group A');
  final gB = s.createGroup(db, tid, 'Group B');
  final names = <String, List<String>>{
    'A': ['Rangpur Tigers', 'Dhaka Warriors', 'Sylhet Strikers', 'Rajshahi Kings'],
    'B': ['Khulna Warriors', 'Bogura Lions', 'Dinajpur Stars', 'Barishal Kings'],
  };
  final team = <String, int>{};
  names.forEach((g, list) {
    for (final n in list) {
      team[n] = s.createTeam(db, n);
      s.registerTeam(db, tid, team[n]!, g == 'A' ? gA : gB);
    }
  });

  void play(int g, String a, String b, int ra, int wa, String oa, int rb,
      int wb, String ob) {
    final m = s.createMatch(db,
        tournamentId: tid, groupId: g, teamAId: team[a]!, teamBId: team[b]!);
    svc.submitResult(db, org, tid, m, {
      'resultType': 'completed',
      'innings': [
        {'battingTeamId': team[a], 'runs': ra, 'wickets': wa, 'overs': oa},
        {'battingTeamId': team[b], 'runs': rb, 'wickets': wb, 'overs': ob},
      ],
    });
  }

  play(gA, 'Rangpur Tigers', 'Dhaka Warriors', 172, 6, '20.0', 168, 8, '20.0');
  play(gA, 'Sylhet Strikers', 'Rajshahi Kings', 141, 10, '18.4', 142, 3, '16.5');
  play(gB, 'Khulna Warriors', 'Bogura Lions', 155, 7, '20.0', 120, 10, '17.2');
  svc.submitResult(
      db,
      org,
      tid,
      s.createMatch(db,
          tournamentId: tid,
          groupId: gB,
          teamAId: team['Dinajpur Stars']!,
          teamBId: team['Barishal Kings']!),
      {'resultType': 'no_result'});
  s.createMatch(db,
      tournamentId: tid,
      groupId: gA,
      teamAId: team['Rangpur Tigers']!,
      teamBId: team['Sylhet Strikers']!);
  return tid;
}
