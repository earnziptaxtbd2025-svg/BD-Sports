import 'dart:async';
import 'dart:convert';

import 'package:bsp_knockout_ui/bsp_knockout_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MatchDto match(String id, int no, int round, int pos, {TeamRef? a, TeamRef? b, String status = 'upcoming', String? winner, bool needsAdvance = false, String? next, String? nextSlot, String type = 'SEMI_FINAL'}) =>
    MatchDto(
      id: id,
      matchNumber: no,
      roundNumber: round,
      roundType: type,
      bracketPosition: pos,
      status: status,
      isBye: false,
      teamA: a,
      teamB: b,
      waitingA: a == null,
      waitingB: b == null,
      scoreA: status == 'completed' ? 2 : null,
      scoreB: status == 'completed' ? 1 : null,
      winnerTeamId: winner,
      advanced: false,
      needsAdvance: needsAdvance,
      nextMatchId: next,
      nextSlot: nextSlot,
    );

BracketDto sample({bool champion = false}) {
  const t1 = TeamRef(id: '1', name: 'Dhaka Abahani');
  const t2 = TeamRef(id: '2', name: 'Mohammedan');
  const t3 = TeamRef(id: '3', name: 'Rahmatganj');
  const t4 = TeamRef(id: '4', name: 'Sheikh Jamal');
  return BracketDto(
    state: 'ready',
    tournament: TournamentDto(
      id: '1',
      name: 'Knockout Cup',
      status: 'ongoing',
      progressionStatus: 'in_progress',
      currentRound: 1,
      currentRoundLabel: 'Semi-Final',
      totalTeams: 4,
      byes: 0,
      hasThirdPlace: false,
      champion: champion ? t1 : null,
      championDeclared: champion,
    ),
    stats: const StatsDto(totalMatches: 3, completed: 1, ongoing: 0, upcoming: 2),
    rounds: [
      RoundDto(roundNumber: 1, roundType: 'SEMI_FINAL', label: 'Semi-Final', isFinal: false, totalMatches: 2, completedMatches: 1, byes: 0, matches: [
        match('10', 1, 1, 0, a: t1, b: t2, status: 'completed', winner: '1', needsAdvance: true, next: '12', nextSlot: 'A'),
        match('11', 2, 1, 1, a: t3, b: t4, next: '12', nextSlot: 'B'),
      ]),
      RoundDto(roundNumber: 2, roundType: 'FINAL', label: 'Final', isFinal: true, totalMatches: 1, completedMatches: 0, byes: 0, matches: [
        match('12', 3, 2, 0, a: t1, type: 'FINAL'),
      ]),
    ],
  );
}

class FakeApi extends KnockoutApi {
  FakeApi({required this.bracketData, this.conflictList = const []}) : super(baseUrl: 'http://localhost/api');

  BracketDto bracketData;
  List<ConflictDto> conflictList;
  final advanced = <String>[];
  final stream = StreamController<SseMessage>.broadcast();
  int bracketCalls = 0;

  @override
  Future<BracketDto> bracket(String tournamentId) async {
    bracketCalls++;
    return bracketData;
  }

  @override
  Future<List<ConflictDto>> conflicts(String tournamentId) async => conflictList;

  @override
  Future<void> advance(String tournamentId, String matchId) async => advanced.add(matchId);

  @override
  Future<HistoryPageDto> history(String tournamentId, {int limit = 30, int? before}) async => const HistoryPageDto(entries: []);

  @override
  Stream<SseMessage> events(String tournamentId) => stream.stream;
}

void main() {
  test('SSE parser: ready/change events, comments and retry lines are handled', () async {
    final raw = 'retry: 3000\n\nevent: ready\ndata: {}\n\n: keep-alive\n\nevent: change\ndata: {"at":"x"}\n\n';
    final out = await parseSse(Stream.value(utf8.encode(raw))).toList();
    expect(out.map((m) => m.event).toList(), ['ready', 'change']);
    expect(out.last.data, '{"at":"x"}');
  });

  test('history sentences', () {
    const e = HistoryEntryDto(
      id: 1,
      action: 'ADVANCED',
      matchId: '10',
      matchNumber: 1,
      roundLabel: 'Semi-Final',
      toTeam: TeamRef(id: '1', name: 'Alpha'),
      targetMatchNumber: 3,
      loserTeam: TeamRef(id: '2', name: 'Beta'),
      loserTargetMatchNumber: 4,
    );
    expect(describeHistory(e), 'Alpha advanced from Semi-Final match 1 to match 3; Beta moved to match 4.');
    const champ = HistoryEntryDto(id: 2, action: 'CHAMPION_DECLARED', matchId: '12', roundLabel: 'Final', toTeam: TeamRef(id: '1', name: 'Alpha'));
    expect(describeHistory(champ), 'Alpha declared Champion.');
  });

  test('format helpers', () {
    expect(initials('Dhaka Abahani Club'), 'DA');
    expect(initials(''), '?');
    expect(safeUrl('https://x.test/a.png'), isNotNull);
    expect(safeUrl('javascript:alert(1)'), isNull);
    expect(fmtTime('2026-12-01T10:00:00Z'), '1 Dec 2026, 16:00');
    expect(roundWord('QUARTER_FINAL'), 'Quarter-Final');
  });

  test('controller: loads, advances through the backend, and refreshes on a live change', () async {
    final api = FakeApi(bracketData: sample());
    final c = KnockoutController(api: api, tournamentId: '1', organizer: true, live: true, liveDebounce: const Duration(milliseconds: 10));
    await c.start();
    expect(c.data!.tournament.name, 'Knockout Cup');
    await c.advance(c.data!.rounds.first.matches.first);
    expect(api.advanced, ['10']);
    expect(c.notice!.text, 'Match 1 winner advanced.');

    final before = api.bracketCalls;
    api.stream.add(const SseMessage('ready', '{}'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(c.liveOn, isTrue);
    api.stream.add(const SseMessage('change', '{}'));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(api.bracketCalls, greaterThan(before));
    api.stream.add(const SseMessage('error', ''));
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(c.liveOn, isFalse);
    c.dispose();
  });

  testWidgets('renders the bracket, the champion banner and the organizer action queue', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final api = FakeApi(bracketData: sample(champion: true));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: KnockoutBracketView(api: api, tournamentId: '1', organizer: true, live: false))),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Knockout Cup'), findsOneWidget);
    expect(find.text('Dhaka Abahani are Champions'), findsOneWidget);
    expect(find.text('Action required (1)'), findsOneWidget);
    expect(find.text('Advance winner'), findsWidgets);
    expect(find.text('Waiting for Winner'), findsWidgets);
    expect(find.text('Progression history'), findsOneWidget);

    await tester.pumpWidget(const SizedBox()); // dispose: cancels timers
  });

  testWidgets('public view shows no organizer actions', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final api = FakeApi(bracketData: sample());
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: KnockoutBracketView(api: api, tournamentId: '1', live: false))),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Advance winner'), findsNothing);
    expect(find.text('Auto-refresh'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
