import 'package:bd_sports/features/fixture/fixture.dart';

final DateTime testNow = DateTime.utc(2026, 11, 23, 4);

List<FixtureTeam> makeTeams(int count) => <FixtureTeam>[
      for (var i = 1; i <= count; i++)
        FixtureTeam(teamId: 't$i', teamName: 'Team $i', seed: i, position: i - 1),
    ];

FixturePlan generate(
  int teamCount,
  FixtureConfiguration config, {
  List<List<String>>? groups,
  List<FixtureTeam>? teams,
}) {
  return FixtureGenerator.generate(GenerationInput(
    fixtureId: 'fx1',
    tournamentId: 'tour1',
    createdBy: 'u1',
    teams: teams ?? makeTeams(teamCount),
    configuration: config,
    now: testNow,
    groups: groups,
  ));
}

FixtureConfiguration cfg(
  FixtureFormat format, {
  RoundRobinType roundRobin = RoundRobinType.single,
  int? groups,
  int? qualifiers,
  bool reset = false,
}) =>
    FixtureConfiguration(
      format: format,
      roundRobin: roundRobin,
      groupCount: groups,
      qualifiersPerGroup: qualifiers,
      enableResetFinal: reset,
    );
