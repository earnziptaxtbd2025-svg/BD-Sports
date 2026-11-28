import 'package:bd_sports/features/standings/domain/standings_models.dart';
import 'package:bd_sports/features/standings/engine/football_standings_engine.dart';
import 'package:flutter_test/flutter_test.dart';

StandingsTeam team(String id, String name, {String? group, bool approved = true}) =>
    StandingsTeam(teamId: id, name: name, groupId: group, isApproved: approved);

StandingsMatch match(
  String id,
  String home,
  String away,
  int? hg,
  int? ag, {
  String? group,
  bool completed = true,
  bool finalResult = true,
  bool football = true,
}) =>
    StandingsMatch(
      id: id,
      homeTeamId: home,
      awayTeamId: away,
      homeGoals: hg,
      awayGoals: ag,
      groupId: group,
      isCompleted: completed,
      hasFinalResult: finalResult,
      isFootball: football,
    );

StandingRow row(StandingsResult r, String teamId, {int table = 0}) =>
    r.tables[table].rows.firstWhere((x) => x.teamId == teamId);

StandingsResult league(List<StandingsTeam> teams, List<StandingsMatch> matches) =>
    FootballStandingsEngine.calculate(
      format: StandingsFormat.league,
      teams: teams,
      matches: matches,
    );

void main() {
  final rangpur = team('r', 'Rangpur FC');
  final dhaka = team('d', 'Dhaka FC');
  final bogra = team('b', 'Bogra FC');
  final sylhet = team('s', 'Sylhet Star');

  test('a win gives 3 points to the winner and 0 to the loser', () {
    final r = league([rangpur, dhaka], [match('1', 'r', 'd', 3, 1)]);
    final w = row(r, 'r');
    final l = row(r, 'd');
    expect([w.mp, w.w, w.d, w.l, w.points, w.gf, w.ga, w.gd], [1, 1, 0, 0, 3, 3, 1, 2]);
    expect([l.mp, l.w, l.d, l.l, l.points, l.gf, l.ga, l.gd], [1, 0, 0, 1, 0, 1, 3, -2]);
    expect(w.winPct, 100);
    expect(l.winPct, 0);
    expect(r.countedMatches, 1);
  });

  test('a draw gives 1 point each, home and away are treated the same', () {
    final r = league([rangpur, bogra], [match('1', 'r', 'b', 2, 2)]);
    expect(row(r, 'r').points, 1);
    expect(row(r, 'b').points, 1);
    expect(row(r, 'r').d, 1);
    expect(row(r, 'b').gd, 0);
  });

  test('a loss as the away team is counted correctly', () {
    final r = league([rangpur, dhaka], [match('1', 'r', 'd', 2, 0)]);
    expect(row(r, 'd').l, 1);
    expect(row(r, 'd').ga, 2);
    expect(row(r, 'd').gf, 0);
  });

  test('several matches add up and the table is ranked', () {
    final r = league(
      [rangpur, dhaka, bogra, sylhet],
      [
        match('1', 'r', 'd', 3, 1),
        match('2', 'b', 's', 2, 2),
        match('3', 'r', 'b', 1, 0),
        match('4', 'd', 's', 0, 4),
        match('5', 'r', 's', 2, 2),
      ],
    );
    final rows = r.tables.single.rows;
    // Rangpur: W W D = 7, GF 6, GA 3. Sylhet: D D W = 5, GF 8, GA 4.
    expect(rows.map((x) => x.teamId).toList(), ['r', 's', 'b', 'd']);
    expect(rows[0].points, 7);
    expect(rows[0].gd, 3);
    expect(rows[1].points, 5);
    expect(rows[1].gd, 4);
    expect(rows.map((x) => x.position).toList(), [1, 2, 3, 4]);
    expect(rows.any((x) => x.tied), isFalse);
  });

  test('equal points: the better goal difference ranks higher', () {
    // A and B both have 3 points; A won 8-1 (GD +7), B won 3-0 over a different side (GD +3).
    final a = team('a', 'Team A');
    final b = team('b', 'Team B');
    final x = team('x', 'Team X');
    final y = team('y', 'Team Y');
    final r = league(
      [a, b, x, y],
      [match('1', 'a', 'x', 8, 1), match('2', 'b', 'y', 3, 0)],
    );
    final ids = r.tables.single.rows.map((e) => e.teamId).toList();
    expect(ids.indexOf('a') < ids.indexOf('b'), isTrue);
    expect(row(r, 'a').gd, 7);
    expect(row(r, 'b').gd, 3);
  });

  test('equal points and goal difference: more goals scored ranks higher', () {
    final a = team('a', 'Team A');
    final b = team('b', 'Team B');
    final x = team('x', 'Team X');
    final y = team('y', 'Team Y');
    final r = league(
      [a, b, x, y],
      [match('1', 'a', 'x', 3, 1), match('2', 'b', 'y', 2, 0)],
    );
    final rows = r.tables.single.rows;
    expect(rows.first.teamId, 'a');
    expect(rows.first.position, 1);
    expect(rows[1].position, 2);
  });

  test('teams equal on points, GD and GF share a position (1, 2, 2, 4) and are marked tied',
      () {
    final a = team('a', 'Alpha');
    final b = team('b', 'Bravo');
    final c = team('c', 'Charlie');
    final d = team('d', 'Delta');
    final r = league(
      [a, b, c, d],
      [
        match('1', 'a', 'd', 5, 0),
        match('2', 'b', 'd', 2, 0),
        match('3', 'c', 'd', 2, 0),
      ],
    );
    final rows = r.tables.single.rows;
    expect(rows.map((x) => x.position).toList(), [1, 2, 2, 4]);
    expect(rows.map((x) => x.tied).toList(), [false, true, true, false]);
    // Order inside the tie is only by name, to keep the screen stable.
    expect(rows[1].teamName, 'Bravo');
    expect(rows[2].teamName, 'Charlie');
    expect(r.hasTies, isTrue);
  });

  test('groups have separate tables and teams never mix', () {
    final a1 = team('a1', 'A One', group: 'ga');
    final a2 = team('a2', 'A Two', group: 'ga');
    final b1 = team('b1', 'B One', group: 'gb');
    final b2 = team('b2', 'B Two', group: 'gb');
    final r = FootballStandingsEngine.calculate(
      format: StandingsFormat.group,
      groups: const [
        StandingsGroup(id: 'ga', name: 'Group A'),
        StandingsGroup(id: 'gb', name: 'Group B'),
      ],
      teams: [a1, a2, b1, b2],
      matches: [
        match('1', 'a1', 'a2', 2, 0, group: 'ga'),
        match('2', 'b1', 'b2', 1, 1, group: 'gb'),
      ],
    );
    expect(r.tables.length, 2);
    expect(r.tables[0].groupName, 'Group A');
    expect(r.tables[0].rows.map((x) => x.teamId).toSet(), {'a1', 'a2'});
    expect(r.tables[1].rows.map((x) => x.teamId).toSet(), {'b1', 'b2'});
    expect(row(r, 'a1').points, 3);
    expect(row(r, 'b1', table: 1).points, 1);
  });

  test('group + knockout shows the group tables only', () {
    final a1 = team('a1', 'A One', group: 'ga');
    final a2 = team('a2', 'A Two', group: 'ga');
    final r = FootballStandingsEngine.calculate(
      format: StandingsFormat.groupKnockout,
      groups: const [StandingsGroup(id: 'ga', name: 'Group A')],
      teams: [a1, a2],
      matches: [match('1', 'a1', 'a2', 1, 0, group: 'ga')],
    );
    expect(r.tables.single.groupName, 'Group A');
  });

  test('a group match between teams of different groups is not counted', () {
    final a1 = team('a1', 'A One', group: 'ga');
    final b1 = team('b1', 'B One', group: 'gb');
    final r = FootballStandingsEngine.calculate(
      format: StandingsFormat.group,
      groups: const [
        StandingsGroup(id: 'ga', name: 'A'),
        StandingsGroup(id: 'gb', name: 'B'),
      ],
      teams: [a1, b1],
      matches: [match('1', 'a1', 'b1', 1, 0, group: 'ga')],
    );
    expect(r.countedMatches, 0);
    expect(r.skipped.single.reason, SkipReason.groupMismatch);
  });

  test('a match without a group is not counted in a group format', () {
    final a1 = team('a1', 'A One', group: 'ga');
    final a2 = team('a2', 'A Two', group: 'ga');
    final r = FootballStandingsEngine.calculate(
      format: StandingsFormat.group,
      groups: const [StandingsGroup(id: 'ga', name: 'A')],
      teams: [a1, a2],
      matches: [match('1', 'a1', 'a2', 1, 0)],
    );
    expect(r.skipped.single.reason, SkipReason.notAGroupMatch);
  });

  test('teams without a group are still shown, in their own table', () {
    final a1 = team('a1', 'A One', group: 'ga');
    final lone = team('z', 'No Group');
    final r = FootballStandingsEngine.calculate(
      format: StandingsFormat.group,
      groups: const [StandingsGroup(id: 'ga', name: 'A')],
      teams: [a1, lone],
      matches: const [],
    );
    expect(r.tables.length, 2);
    expect(r.tables.last.groupId, isNull);
    expect(r.tables.last.rows.single.teamId, 'z');
  });

  test('matches that are not completed never change the table', () {
    final r = league([rangpur, dhaka], [
      match('1', 'r', 'd', 5, 0, completed: false),
    ]);
    expect(row(r, 'r').mp, 0);
    expect(r.countedMatches, 0);
    expect(r.skipped.single.reason, SkipReason.notCompleted);
    expect(r.problemCount, 0, reason: 'an unplayed match is not a problem');
  });

  test('a completed match without a saved final result is not counted', () {
    final r = league([rangpur, dhaka], [
      match('1', 'r', 'd', 1, 0, finalResult: false),
    ]);
    expect(r.countedMatches, 0);
    expect(r.skipped.single.reason, SkipReason.noFinalResult);
    expect(r.problemCount, 1);
  });

  test('invalid goals are not counted', () {
    for (final goals in <int?>[null, -1, 100]) {
      final r = league([rangpur, dhaka], [match('1', 'r', 'd', goals, 1)]);
      expect(r.countedMatches, 0, reason: 'goals $goals');
      expect(r.skipped.single.reason, SkipReason.invalidScore);
    }
    expect(
      league([rangpur, dhaka], [match('1', 'r', 'd', 99, 0)]).countedMatches,
      1,
    );
  });

  test('non-football matches are ignored', () {
    final r = league([rangpur, dhaka], [match('1', 'r', 'd', 1, 0, football: false)]);
    expect(r.countedMatches, 0);
    expect(r.skipped.single.reason, SkipReason.notFootball);
  });

  test('a team against itself and unknown teams are not counted', () {
    final r = league([rangpur, dhaka], [
      match('1', 'r', 'r', 1, 0),
      match('2', 'r', 'ghost', 1, 0),
    ]);
    expect(r.countedMatches, 0);
    expect(r.skipped.map((s) => s.reason).toList(),
        [SkipReason.sameTeam, SkipReason.teamNotInTournament]);
  });

  test('a match with a missing (placeholder) team is not counted', () {
    final r = league([rangpur, dhaka], [
      const StandingsMatch(
        id: '1',
        homeTeamId: null,
        awayTeamId: 'd',
        homeGoals: 1,
        awayGoals: 0,
        isCompleted: true,
        hasFinalResult: true,
      ),
    ]);
    expect(r.skipped.single.reason, SkipReason.teamNotInTournament);
  });

  test('the same match id twice is counted once', () {
    final r = league([rangpur, dhaka], [
      match('1', 'r', 'd', 2, 0),
      match('1', 'r', 'd', 2, 0),
    ]);
    expect(row(r, 'r').mp, 1);
    expect(r.countedMatches, 1);
    expect(r.skipped.single.reason, SkipReason.duplicateMatch);
  });

  test('only approved teams are ranked; their zero rows still appear', () {
    final pending = team('p', 'Pending FC', approved: false);
    final r = league([rangpur, dhaka, pending], const []);
    final rows = r.tables.single.rows;
    expect(rows.map((x) => x.teamId).toSet(), {'r', 'd'});
    expect(rows.every((x) => x.mp == 0 && x.points == 0 && x.winPct == 0), isTrue);
    // Everyone is level, so everyone shares position 1.
    expect(rows.every((x) => x.position == 1 && x.tied), isTrue);
  });

  test('no teams gives an empty table, not an error', () {
    final r = league(const [], const []);
    expect(r.tables.single.rows, isEmpty);
    expect(r.hasTeams, isFalse);
  });

  test('a team listed twice is ranked once', () {
    final r = league([rangpur, rangpur, dhaka], const []);
    expect(r.tables.single.rows.length, 2);
  });

  test('win percentage has one decimal and is 0 with no matches', () {
    expect(FootballStandingsEngine.winPercentage(0, 0), 0);
    expect(FootballStandingsEngine.winPercentage(1, 3), 33.3);
    expect(FootballStandingsEngine.winPercentage(2, 3), 66.7);
    expect(FootballStandingsEngine.winPercentage(3, 3), 100);
  });

  test('the same input always gives the same table (repeatable)', () {
    final teams = [rangpur, dhaka, bogra, sylhet];
    final matches = [
      match('1', 'r', 'd', 3, 1),
      match('2', 'b', 's', 2, 2),
      match('3', 'r', 'b', 1, 0),
    ];
    List<String> signature(StandingsResult r) => [
          for (final x in r.tables.single.rows)
            '${x.position}:${x.teamId}:${x.points}:${x.gd}:${x.gf}',
        ];
    expect(signature(league(teams, matches)), signature(league(teams, matches)));
  });

  test('removing a result removes its effect (recalculation after an edit)', () {
    final teams = [rangpur, dhaka];
    final withResult = league(teams, [match('1', 'r', 'd', 2, 0)]);
    final removed = league(teams, [match('1', 'r', 'd', 2, 0, finalResult: false)]);
    expect(row(withResult, 'r').points, 3);
    expect(row(removed, 'r').points, 0);
  });

  test('128 teams are calculated quickly and consistently', () {
    final teams = [for (var i = 0; i < 128; i++) team('t$i', 'Team $i')];
    final matches = <StandingsMatch>[
      for (var i = 0; i < 128; i++)
        for (var j = i + 1; j < 128; j += 7)
          match('m$i-$j', 't$i', 't$j', (i + j) % 5, (i * j) % 4),
    ];
    final watch = Stopwatch()..start();
    final r = league(teams, matches);
    watch.stop();
    expect(r.tables.single.rows.length, 128);
    expect(watch.elapsedMilliseconds, lessThan(2000));
    final totalW = r.tables.single.rows.fold<int>(0, (a, x) => a + x.w);
    final totalL = r.tables.single.rows.fold<int>(0, (a, x) => a + x.l);
    expect(totalW, totalL, reason: 'every win is somebody\'s loss');
    final gf = r.tables.single.rows.fold<int>(0, (a, x) => a + x.gf);
    final ga = r.tables.single.rows.fold<int>(0, (a, x) => a + x.ga);
    expect(gf, ga, reason: 'every goal scored is a goal conceded');
  });
}
