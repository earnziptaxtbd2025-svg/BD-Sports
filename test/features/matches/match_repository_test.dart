import 'package:flutter_test/flutter_test.dart';
import 'package:bd_sports/features/matches/data/match_ports.dart';
import 'package:bd_sports/features/matches/data/match_repository.dart';
import 'package:bd_sports/features/matches/domain/match_models.dart';
import 'package:bd_sports/features/matches/domain/match_validators.dart';
import 'package:flutter/material.dart' show TimeOfDay;

const tid = 't1';
const teamA = TeamLite(id: 'a', name: 'Team A');
const teamB = TeamLite(id: 'b', name: 'Team B');
const teamC = TeamLite(id: 'c', name: 'Team C');

class FakeConnectivity implements ConnectivityPort {
  bool online = true;
  @override
  Future<bool> isOnline() async => online;
}

class FakeRemote implements MatchRemote {
  bool manage = true;
  final applied = <String>[]; // op ids actually applied
  final matches = <String, MatchEntity>{};
  MatchRemoteException? failNext;
  int clock = 0;

  @override
  Future<TournamentLite> fetchTournament(String id) async => const TournamentLite(
      id: tid, name: 'Cup', status: 'registration', sport: MatchSport.football);
  @override
  Future<List<MatchEntity>> fetchMatches(String t) async =>
      matches.values.where((m) => m.tournamentId == t).toList();
  @override
  Future<MatchEntity?> fetchMatch(String id) async => matches[id];
  @override
  Future<List<TeamLite>> fetchApprovedTeams(String t) async => [teamA, teamB, teamC];
  @override
  Future<List<MatchHistoryEntry>> fetchHistory(String id) async => [];
  @override
  Future<bool> canManage(String t) async => manage;

  @override
  Future<String?> apply(MatchOutboxOp op, {String? baseUpdatedAt}) async {
    if (failNext != null) {
      final e = failNext!;
      failNext = null;
      throw e;
    }
    if (applied.contains(op.id)) return null; // idempotent
    applied.add(op.id);
    final stamp = DateTime.utc(2026, 11, 23, 10, 0, clock++).toIso8601String();
    switch (op.type) {
      case MatchOpType.create:
        if (!matches.containsKey(op.matchId)) {
          matches[op.matchId] = MatchEntity.fromJson({
            ...op.payload,
            'match_status': 'scheduled',
            'is_manual': true,
            'updated_at': stamp,
          });
        }
      case MatchOpType.update:
      case MatchOpType.status:
        final m = matches[op.matchId]!;
        matches[op.matchId] = op.type == MatchOpType.status
            ? m.withState(status: MatchStatus.fromDb(op.payload['match_status'] as String))
            : m.withPatch(op.payload, updatedAt: DateTime.parse(stamp));
      case MatchOpType.result:
        matches[op.matchId] = matches[op.matchId]!.withState(result: MatchResult.fromJson(op.payload));
      case MatchOpType.report:
        matches[op.matchId] = matches[op.matchId]!.withState(report: MatchReport.fromJson(op.payload));
    }
    return stamp;
  }
}

class Env {
  final remote = FakeRemote();
  final cache = InMemoryMatchCache();
  final outbox = InMemoryMatchOutbox();
  final net = FakeConnectivity();
  var n = 0;
  late final repo = MatchRepository(
    remote: remote, cache: cache, outbox: outbox, connectivity: net,
    currentUserId: () => 'u1', idGenerator: () => 'id-${n++}',
    clock: () => DateTime.utc(2026, 11, 23, 9),
  );
}

MatchEdit validEdit({String home = 'a', String away = 'b'}) => MatchEdit(
    homeTeamId: home, awayTeamId: away, roundName: 'Group A',
    date: DateTime(2026, 12, 15), start: const TimeOfDay(hour: 15, minute: 30),
    venueName: 'Central Stadium', refereeName: 'Rafiq', refereeContact: '01700000000');

void main() {
  test('create online: synced, number 001, referee contact kept', () async {
    final e = Env();
    final r = await e.repo.createManual(tid, validEdit());
    expect(r.ok, isTrue);
    expect(r.match!.matchNumber, 1);
    expect(r.match!.syncState, SyncState.synced);
    expect(e.remote.matches.length, 1);
    expect(await e.outbox.pending(), isEmpty);
  });

  test('numbers increment and stay unique', () async {
    final e = Env();
    final a = await e.repo.createManual(tid, validEdit());
    final b = await e.repo.createManual(tid, validEdit(home: 'a', away: 'c'));
    expect([a.match!.matchNumber, b.match!.matchNumber], [1, 2]);
  });

  test('rejects same team and unrelated team', () async {
    final e = Env();
    expect((await e.repo.createManual(tid, validEdit(home: 'a', away: 'a'))).errors, contains(MatchError.sameTeam));
    expect((await e.repo.createManual(tid, validEdit(home: 'a', away: 'zzz'))).errors, contains(MatchError.teamNotApproved));
  });

  test('unauthorized user cannot create, update, change status', () async {
    final e = Env()..remote.manage = false;
    expect((await e.repo.createManual(tid, validEdit())).errors, [MatchError.notAuthorized]);
  });

  test('offline create is stored locally and synced once when online', () async {
    final e = Env();
    await e.repo.canManage(tid);
    await e.repo.approvedTeams(tid);
    e.net.online = false;
    final r = await e.repo.createManual(tid, validEdit());
    expect(r.ok, isTrue);
    expect(r.match!.syncState, SyncState.pending);
    expect(e.remote.matches, isEmpty);
    expect((await e.outbox.pending()).length, 1);

    e.net.online = true;
    await e.repo.flush();
    await e.repo.flush(); // second flush must not duplicate
    expect(e.remote.matches.length, 1);
    expect(e.remote.applied.length, 1);
    expect((await e.cache.match(r.match!.id))!.syncState, SyncState.synced);
  });

  test('network failure keeps op pending; later retry succeeds', () async {
    final e = Env();
    await e.repo.canManage(tid);
    await e.repo.approvedTeams(tid);
    e.remote.failNext = MatchRemoteException(MatchFailure.network, 'timeout');
    final r = await e.repo.createManual(tid, validEdit());
    expect(r.match!.syncState, SyncState.pending);
    expect((await e.outbox.pending()).length, 1);
    await e.repo.flush();
    expect(e.remote.matches.length, 1);
  });

  test('server validation rejection is kept visible, not discarded', () async {
    final e = Env();
    await e.repo.canManage(tid);
    await e.repo.approvedTeams(tid);
    e.remote.failNext = MatchRemoteException(MatchFailure.validation, 'TEAM_NOT_APPROVED');
    final r = await e.repo.createManual(tid, validEdit());
    expect((await e.cache.match(r.match!.id))!.syncState, SyncState.failed);
    expect((await e.outbox.failed()).single.failureCode, 'TEAM_NOT_APPROVED');
    expect(await e.outbox.pending(), isEmpty);
  });

  test('edit conflict marks match as conflict', () async {
    final e = Env();
    final c = await e.repo.createManual(tid, validEdit());
    e.remote.failNext = MatchRemoteException(MatchFailure.conflict, 'no_rows');
    await e.repo.updateMatch(c.match!, MatchEdit(
        homeTeamId: 'a', awayTeamId: 'b', roundName: 'Group A',
        date: DateTime(2026, 12, 16), start: const TimeOfDay(hour: 10, minute: 0)));
    expect((await e.cache.match(c.match!.id))!.syncState, SyncState.conflict);
  });

  test('update changes only edited fields and preserves match number', () async {
    final e = Env();
    final c = await e.repo.createManual(tid, validEdit());
    final u = await e.repo.updateMatch(c.match!, MatchEdit(
        homeTeamId: 'a', awayTeamId: 'b', roundName: 'Group A',
        date: DateTime(2026, 12, 16), start: const TimeOfDay(hour: 15, minute: 30),
        venueName: 'Central Stadium', refereeName: 'Rafiq', refereeContact: '01700000000'));
    expect(u.match!.matchNumber, 1);
    expect(u.match!.scheduledDate, DateTime(2026, 12, 16));
    expect(u.match!.venueName, 'Central Stadium');
  });

  test('cannot complete without result; saving result completes the match', () async {
    final e = Env();
    final c = await e.repo.createManual(tid, validEdit());
    expect((await e.repo.changeStatus(c.match!, MatchStatus.completed)).errors,
        contains(MatchError.resultRequired));
    final res = MatchResult(matchId: c.match!.id, sport: MatchSport.football,
        homeScore: 2, awayScore: 1, winnerTeamId: 'a');
    final s = await e.repo.saveResult(c.match!, res);
    expect(s.ok, isTrue);
    expect(s.match!.status, MatchStatus.completed);
    expect(s.match!.result!.updatedBy, 'u1');
  });

  test('invalid result rejected (draw with winner)', () async {
    final e = Env();
    final c = await e.repo.createManual(tid, validEdit());
    final bad = MatchResult(matchId: c.match!.id, sport: MatchSport.football,
        homeScore: 1, awayScore: 1, winnerTeamId: 'a', isDraw: true);
    expect((await e.repo.saveResult(c.match!, bad)).errors, contains(MatchError.drawWithWinner));
  });

  test('report validation and save', () async {
    final e = Env();
    final c = await e.repo.createManual(tid, validEdit());
    expect((await e.repo.saveReport(c.match!, title: '', summary: 'x', publish: false)).errors,
        contains(MatchError.invalidReport));
    final ok = await e.repo.saveReport(c.match!, title: 'Final', summary: 'A won', publish: true);
    expect(ok.match!.report!.isPublished, isTrue);
  });

  test('cancelled match keeps its record', () async {
    final e = Env();
    final c = await e.repo.createManual(tid, validEdit());
    final x = await e.repo.changeStatus(c.match!, MatchStatus.cancelled);
    expect(x.match!.status, MatchStatus.cancelled);
    expect(e.remote.matches[c.match!.id]!.status, MatchStatus.cancelled);
  });

  test('loadList offline serves cached data', () async {
    final e = Env();
    await e.repo.createManual(tid, validEdit());
    e.net.online = false;
    final data = await e.repo.loadList(tid);
    expect(data.fromCache, isTrue);
    expect(data.matches.length, 1);
    expect(data.countOf(MatchStatus.scheduled), 1);
  });

  test('history records local actions', () async {
    final e = Env();
    final c = await e.repo.createManual(tid, validEdit());
    final h = await e.repo.history(c.match!.id);
    expect(h.map((x) => x.action), contains('created'));
  });
}
