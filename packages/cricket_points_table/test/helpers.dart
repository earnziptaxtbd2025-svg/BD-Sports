import 'package:bd_sports_cricket_points_table/data/database.dart';
import 'package:bd_sports_cricket_points_table/data/models.dart';
import 'package:bd_sports_cricket_points_table/data/setup.dart' as s;
import 'package:bd_sports_cricket_points_table/service.dart' as svc;

class World {
  final Db db;
  final Actor admin;
  final Actor organizer;
  final int tid;
  final Map<String?, int?> gid;
  final Map<String, int> team;

  World(this.db, this.admin, this.organizer, this.tid, this.gid, this.team);

  int match(String a, String b,
          {String? g, int? oversAllotted, String status = 'scheduled'}) =>
      s.createMatch(db,
          tournamentId: tid,
          groupId: gid[g],
          teamAId: team[a]!,
          teamBId: team[b]!,
          oversAllotted: oversAllotted,
          status: status);

  Map<String, Object?> inn(String name, int runs, int wickets, String overs) =>
      {'battingTeamId': team[name], 'runs': runs, 'wickets': wickets, 'overs': overs};

  svc.SubmitOutcome submit(int mid, Map<String, Object?> body, {Actor? actor}) =>
      svc.submitResult(db, actor ?? organizer, tid, mid, body);

  svc.SubmitOutcome completed(
          int mid, Map<String, Object?> i1, Map<String, Object?> i2) =>
      submit(mid, {
        'resultType': 'completed',
        'innings': [i1, i2],
      });

  List<svc.StandingView> table({String? g}) {
    final r = svc.getStandings(db, tid, g == null ? null : gid[g]);
    return r.groups.firstWhere((x) => g == null || x.id == gid[g]).rows;
  }

  svc.StandingView row(String name, {String? g}) =>
      table(g: g).firstWhere((r) => r.teamId == team[name]);
}

World world({
  List<String> teamNames = const ['Alpha', 'Bravo', 'Charlie', 'Delta'],
  int overs = 20,
  List<String>? groups,
  int? winPoints,
  int? noResultPoints,
  int? tiePoints,
  String sport = 'cricket',
}) {
  final db = Db();
  final admin = Actor(
      id: s.createUser(db, name: 'Admin', role: 'admin', token: 'adm'),
      name: 'Admin',
      role: 'admin');
  final orgId = s.createUser(db, name: 'Org', role: 'organizer', token: 'org');
  final organizer = Actor(id: orgId, name: 'Org', role: 'organizer');
  final tid = s.createTournament(db,
      name: 'Test Cup',
      format: 'T$overs',
      overs: overs,
      organizerId: orgId,
      winPoints: winPoints,
      noResultPoints: noResultPoints,
      tiePoints: tiePoints,
      sport: sport);
  final gid = <String?, int?>{};
  for (final g in (groups ?? <String?>[null])) {
    gid[g] = g != null ? s.createGroup(db, tid, g) : null;
  }
  final team = <String, int>{};
  for (var i = 0; i < teamNames.length; i++) {
    final n = teamNames[i];
    team[n] = s.createTeam(db, n);
    final g = groups != null ? groups[i % groups.length] : null;
    s.registerTeam(db, tid, team[n]!, gid[g]);
  }
  return World(db, admin, organizer, tid, gid, team);
}
