// DEVELOPMENT ONLY — creates a throw-away database with fictional data so the UI can be viewed.
// Refuses to run in production. Never used by the application or the tests.
// Run:  dart run tool/dev_seed.dart
import 'dart:io';

import 'package:bd_sports_platform/bd_sports_platform.dart';
import 'package:path/path.dart' as p;

void main() {
  final env = Platform.environment;
  if (env['NODE_ENV'] == 'production' || env['DART_ENV'] == 'production') {
    stderr.writeln('dev-seed refuses to run when the environment is production');
    exit(1);
  }

  final dbPath = env['DATABASE_PATH'] ?? p.join(findProjectRoot(), 'data', 'dev.sqlite');
  Directory(p.dirname(dbPath)).createSync(recursive: true);
  final db = openDatabase(dbPath);

  final existing = db.select('SELECT COUNT(*) AS n FROM tournaments').first['n'] as int;
  if (existing > 0) {
    stderr.writeln('$dbPath already contains data; delete it first to re-seed.');
    exit(1);
  }

  final admin = createUser(db, name: 'Dev Admin', role: 'admin');
  final organizer = createUser(db, name: 'Dev Organizer', role: 'organizer');
  final organizerActor = Actor(id: organizer.id, name: organizer.name, role: organizer.role);

  int insert(String sql, List<Object?> args) {
    db.execute(sql, args);
    return db.lastInsertRowId;
  }

  int tournament(String name, String format) => insert(
      'INSERT INTO tournaments (name, sport, format, status, organizer_id) VALUES (?, ?, ?, ?, ?)',
      [name, 'football', format, 'ongoing', organizer.id]);

  int team(int tid, String name, [int? groupId, String status = 'approved']) {
    final id = insert('INSERT INTO teams (name) VALUES (?)', [name]);
    db.execute(
        'INSERT INTO tournament_teams (tournament_id, team_id, group_id, status) VALUES (?, ?, ?, ?)',
        [tid, id, groupId, status]);
    return id;
  }

  int match(int tid, int home, int away, [int? groupId]) => insert(
      'INSERT INTO matches (tournament_id, group_id, sport, home_team_id, away_team_id, status) VALUES (?, ?, ?, ?, ?, ?)',
      [tid, groupId, 'football', home, away, 'scheduled']);

  // League: 6 fictional teams, round of results, a few left unplayed
  final league = tournament('Demo Premier League', 'league');
  final names = ['Alpha FC', 'Bravo United', 'Charlie Town', 'Delta Rovers', 'Echo Athletic', 'Foxtrot City'];
  final l = [for (final n in names) team(league, n)];
  const scores = [
    [0, 1, 3, 1], [2, 3, 2, 2], [4, 5, 0, 2], [0, 2, 1, 1],
    [1, 3, 0, 0], [4, 0, 2, 3], [5, 1, 1, 0], [2, 4, 2, 2],
  ];
  for (final s in scores) {
    final id = match(league, l[s[0]], l[s[1]]);
    submitResult(db, organizerActor, id, {'homeGoals': s[2], 'awayGoals': s[3]});
  }
  match(league, l[3], l[5]); // scheduled, must not count

  // Group stage
  final groupT = tournament('Demo Group Cup', 'group');
  final gA = insert('INSERT INTO tournament_groups (tournament_id, name) VALUES (?, ?)', [groupT, 'Group A']);
  final gB = insert('INSERT INTO tournament_groups (tournament_id, name) VALUES (?, ?)', [groupT, 'Group B']);
  final a = [for (final n in ['Apex FC', 'Bolt FC', 'Crest FC', 'Dune FC']) team(groupT, n, gA)];
  final b = [for (final n in ['Ember FC', 'Flux FC', 'Gale FC', 'Halo FC']) team(groupT, n, gB)];
  for (final (grp, teams) in [(gA, a), (gB, b)]) {
    var k = 0;
    for (var i = 0; i < teams.length; i++) {
      for (var j = i + 1; j < teams.length; j++) {
        final id = match(groupT, teams[i], teams[j], grp);
        if (k++ < 4) {
          submitResult(db, organizerActor, id,
              {'homeGoals': (i + k) % 4, 'awayGoals': (j * 2 + k) % 3});
        }
      }
    }
  }

  // A tournament with registered teams but no results yet
  final fresh = tournament('Demo Empty Cup', 'league');
  for (final n in ['Ibis FC', 'Juno FC', 'Kilo FC']) {
    team(fresh, n);
  }

  stdout.writeln('Seeded $dbPath');
  stdout.writeln('League tournament id: $league\nGroup tournament id: $groupT\nEmpty tournament id: $fresh');
  stdout.writeln('Dev organizer token: ${organizer.token}\nDev admin token: ${admin.token}');
  db.dispose();
}
