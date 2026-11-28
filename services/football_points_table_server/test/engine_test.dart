import 'package:bd_sports_platform/bd_sports_platform.dart';
import 'package:test/test.dart';

EngineTeam team(int teamId, String name, [int? groupId, String status = 'approved']) =>
    EngineTeam(teamId: teamId, name: name, groupId: groupId, status: status);

EngineMatch match(int id, int home, int away, Object? homeGoals, Object? awayGoals,
        {int? groupId,
        String status = 'completed',
        String sport = 'football',
        Object? isFinal = 1}) =>
    EngineMatch(
      id: id, sport: sport, status: status, isFinal: isFinal, groupId: groupId,
      homeTeamId: home, awayTeamId: away, homeGoals: homeGoals, awayGoals: awayGoals,
    );

EngineResult league(List<EngineTeam> teams, List<EngineMatch> matches) =>
    calculateStandings(format: 'league', teams: teams, matches: matches);

StandingRow row(EngineResult result, String name, [int tableIndex = 0]) =>
    result.tables[tableIndex].rows.firstWhere((r) => r.teamName == name);

Map<String, Object?> pick(StandingRow r) => {
      'mp': r.mp, 'w': r.w, 'd': r.d, 'l': r.l,
      'points': r.points, 'gf': r.gf, 'ga': r.ga, 'gd': r.gd, 'winPct': r.winPct,
    };

class Rec implements Rankable {
  Rec(this.teamId, this.teamName, this.points, this.gd, this.gf);
  @override
  final int teamId;
  @override
  final String teamName;
  @override
  final int points;
  @override
  final int gd;
  @override
  final int gf;
}

void main() {
  test('TC1 win: Rangpur FC beats Dhaka FC 3-1', () {
    final res = league([team(1, 'Rangpur FC'), team(2, 'Dhaka FC')], [match(1, 1, 2, 3, 1)]);
    expect(pick(row(res, 'Rangpur FC')),
        {'mp': 1, 'w': 1, 'd': 0, 'l': 0, 'points': 3, 'gf': 3, 'ga': 1, 'gd': 2, 'winPct': 100});
    expect(pick(row(res, 'Dhaka FC')),
        {'mp': 1, 'w': 0, 'd': 0, 'l': 1, 'points': 0, 'gf': 1, 'ga': 3, 'gd': -2, 'winPct': 0});
  });

  test('TC2 draw: Rangpur FC 2-2 Bogra FC (home and away treated the same)', () {
    final res = league([team(1, 'Rangpur FC'), team(2, 'Bogra FC')], [match(1, 1, 2, 2, 2)]);
    for (final name in ['Rangpur FC', 'Bogra FC']) {
      expect(pick(row(res, name)),
          {'mp': 1, 'w': 0, 'd': 1, 'l': 0, 'points': 1, 'gf': 2, 'ga': 2, 'gd': 0, 'winPct': 0});
    }
  });

  test('TC3 loss: a team loses 0-2 (as away team)', () {
    final res = league([team(1, 'Home'), team(2, 'Away')], [match(1, 1, 2, 2, 0)]);
    expect(pick(row(res, 'Away')),
        {'mp': 1, 'w': 0, 'd': 0, 'l': 1, 'points': 0, 'gf': 0, 'ga': 2, 'gd': -2, 'winPct': 0});
  });

  test('TC4 multiple matches, four teams: every statistic and ranking', () {
    final teams = [team(1, 'A'), team(2, 'B'), team(3, 'C'), team(4, 'D')];
    final matches = [
      match(1, 1, 2, 3, 0), // A beat B
      match(2, 3, 4, 1, 1), // C draw D
      match(3, 1, 3, 2, 1), // A beat C
      match(4, 2, 4, 0, 2), // D beat B
      match(5, 4, 1, 1, 1), // D draw A
      match(6, 2, 3, 2, 2), // B draw C
    ];
    final res = league(teams, matches);
    final expected = {
      'A': {'mp': 3, 'w': 2, 'd': 1, 'l': 0, 'points': 7, 'gf': 6, 'ga': 2, 'gd': 4, 'winPct': 66.7},
      'D': {'mp': 3, 'w': 1, 'd': 2, 'l': 0, 'points': 5, 'gf': 4, 'ga': 2, 'gd': 2, 'winPct': 33.3},
      'C': {'mp': 3, 'w': 0, 'd': 2, 'l': 1, 'points': 2, 'gf': 4, 'ga': 5, 'gd': -1, 'winPct': 0},
      'B': {'mp': 3, 'w': 0, 'd': 1, 'l': 2, 'points': 1, 'gf': 2, 'ga': 7, 'gd': -5, 'winPct': 0},
    };
    expected.forEach((name, exp) => expect(pick(row(res, name)), exp, reason: name));
    expect(res.tables[0].rows.map((r) => [r.teamName, r.position, r.tied]).toList(), [
      ['A', 1, false], ['D', 2, false], ['C', 3, false], ['B', 4, false],
    ]);
    expect(res.countedMatches, 6);
  });

  test('ranking: PTS, then GD, then GF (spec example: Team A GD +7 beats Team B GD +5 on equal points)', () {
    final recs = [
      Rec(2, 'Team B', 9, 5, 12),
      Rec(1, 'Team A', 9, 7, 10),
      Rec(3, 'Team C', 9, 5, 9),
    ];
    expect(rankRecords(recs).map((r) => [r.record.teamName, r.position]).toList(),
        [['Team A', 1], ['Team B', 2], ['Team C', 3]]);
  });

  test('ranking: teams equal on PTS, GD and GF are shown as tied (shared position), no invented tiebreaker', () {
    final recs = [Rec(1, 'X', 6, 2, 5), Rec(2, 'Y', 6, 2, 5), Rec(3, 'Z', 3, 0, 1)];
    expect(rankRecords(recs).map((r) => [r.position, r.tied]).toList(),
        [[1, true], [1, true], [3, false]]);
  });

  test('TC6 group separation: each group has its own table; teams never mix', () {
    const groups = [GroupInfo(10, 'Group A'), GroupInfo(20, 'Group B')];
    final teams = [team(1, 'A1', 10), team(2, 'A2', 10), team(3, 'B1', 20), team(4, 'B2', 20)];
    final matches = [
      match(1, 1, 2, 1, 0, groupId: 10),
      match(2, 3, 4, 4, 4, groupId: 20),
      match(3, 1, 3, 5, 0, groupId: 10), // cross-group pairing must be ignored
      match(4, 1, 3, 5, 0), // knockout-style match (no group) must not count in group tables
    ];
    final res = calculateStandings(format: 'group', groups: groups, teams: teams, matches: matches);
    expect(res.tables.map((t) => t.groupName).toList(), ['Group A', 'Group B']);
    expect((res.tables[0].rows.map((r) => r.teamName).toList()..sort()), ['A1', 'A2']);
    expect((res.tables[1].rows.map((r) => r.teamName).toList()..sort()), ['B1', 'B2']);
    expect(row(res, 'A1', 0).points, 3);
    expect(row(res, 'B1', 1).points, 1);
    expect(res.skipped.map((s) => [s.matchId, s.reason]).toList(),
        [[3, 'group_mismatch'], [4, 'not_a_group_match']]);
  });

  test('group_knockout format shows group tables only', () {
    final res = calculateStandings(
      format: 'group_knockout',
      groups: const [GroupInfo(1, 'G1')],
      teams: [team(1, 'T1', 1), team(2, 'T2', 1)],
      matches: [match(1, 1, 2, 2, 1, groupId: 1)],
    );
    expect(res.tables.length, 1);
    expect(row(res, 'T1').points, 3);
  });

  test('TC7 incomplete matches never affect standings', () {
    final teams = [team(1, 'A'), team(2, 'B')];
    for (final status in ['scheduled', 'in_progress', 'postponed', 'cancelled']) {
      final res = league(teams, [match(1, 1, 2, 5, 0, status: status)]);
      expect(res.countedMatches, 0, reason: status);
      expect(pick(row(res, 'A')),
          {'mp': 0, 'w': 0, 'd': 0, 'l': 0, 'points': 0, 'gf': 0, 'ga': 0, 'gd': 0, 'winPct': 0},
          reason: status);
    }
    // completed but without a final result / invalid score
    expect(league(teams, [match(1, 1, 2, null, null)]).countedMatches, 0);
    expect(league(teams, [match(1, 1, 2, 1, 0, isFinal: 0)]).countedMatches, 0);
    expect(league(teams, [match(1, 1, 2, -1, 0)]).countedMatches, 0);
    expect(league(teams, [match(1, 1, 2, 1.5, 0)]).countedMatches, 0);
    expect(league(teams, [match(1, 1, 2, '2', 0)]).countedMatches, 0);
  });

  test('non-football matches are ignored', () {
    final res = league([team(1, 'A'), team(2, 'B')], [match(1, 1, 2, 3, 0, sport: 'cricket')]);
    expect(res.countedMatches, 0);
  });

  test('TC8 empty tournament: approved teams appear with zero statistics; unapproved teams do not', () {
    final res = league(
        [team(1, 'A'), team(2, 'B'), team(3, 'Pending', null, 'pending'), team(4, 'Rejected', null, 'rejected')],
        []);
    expect(res.tables[0].rows.map((r) => r.teamName).toList(), ['A', 'B']);
    for (final r in res.tables[0].rows) {
      expect(pick(r),
          {'mp': 0, 'w': 0, 'd': 0, 'l': 0, 'points': 0, 'gf': 0, 'ga': 0, 'gd': 0, 'winPct': 0});
    }
    expect(res.tables[0].rows.every((r) => r.position == 1 && r.tied), isTrue,
        reason: 'all teams tied at zero');
  });

  test('TC8b no teams at all gives an empty table, not an error', () {
    expect(league([], []).tables[0].rows, isEmpty);
  });

  test('TC10 the same match id supplied twice is counted once', () {
    final m = match(1, 1, 2, 3, 1);
    final res = league([team(1, 'A'), team(2, 'B')], [m, m, m]);
    expect(row(res, 'A').mp, 1);
    expect(row(res, 'A').points, 3);
    expect(res.skipped.where((s) => s.reason == 'duplicate_match').length, 2);
  });

  test('matches involving teams that are not approved participants are ignored', () {
    final res = league([team(1, 'A'), team(2, 'B', null, 'pending')], [match(1, 1, 2, 1, 0)]);
    expect(res.countedMatches, 0);
    expect(row(res, 'A').mp, 0);
  });

  test('winPercentage: one decimal, 0 when no matches', () {
    expect(winPercentage(0, 0), 0);
    expect(winPercentage(1, 3), 33.3);
    expect(winPercentage(2, 3), 66.7);
    expect(winPercentage(3, 3), 100);
  });

  test('unsupported format throws', () {
    expect(() => calculateStandings(format: 'swiss', teams: [], matches: []),
        throwsA(predicate((e) => e.toString().contains('Unsupported'))));
  });

  test('scales: 128 teams round robin-ish input is calculated quickly and consistently', () {
    final teams = [
      for (var i = 0; i < 128; i++) team(i + 1, 'T${(i + 1).toString().padLeft(3, '0')}'),
    ];
    final matches = <EngineMatch>[];
    var id = 1;
    for (var i = 1; i <= 128; i++) {
      for (var j = i + 1; j <= 128 && matches.length < 4000; j += 3) {
        matches.add(match(id++, i, j, i % 4, j % 3));
      }
    }
    final sw = Stopwatch()..start();
    final res = league(teams, matches);
    sw.stop();
    final rows = res.tables[0].rows;
    expect(rows.length, 128);
    expect(rows.fold<int>(0, (s, r) => s + r.gf), rows.fold<int>(0, (s, r) => s + r.ga),
        reason: 'league-wide GF must equal GA');
    expect(rows.fold<int>(0, (s, r) => s + r.mp), res.countedMatches * 2);
    expect(sw.elapsedMilliseconds, lessThan(200), reason: 'took ${sw.elapsedMilliseconds}ms');
  });
}
