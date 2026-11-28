import 'package:bsp_knockout_server/bsp_knockout_server.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  group('4 teams', () {
    late MemoryKnockoutRepo repo;
    late KnockoutService svc;
    setUp(() {
      repo = seed(4);
      svc = KnockoutService(repo: repo);
    });

    test('initialize builds the progression map and is idempotent', () async {
      final r = await svc.initializeBracket(tournamentId: '1', actor: org);
      expect([r.teamCount, r.bracketSize, r.rounds, r.byes, r.created, r.linked], [4, 4, 2, 0, 1, 3]);
      final f = at(repo, 2, 0);
      expect(f.roundType, 'FINAL');
      expect([at(repo, 1, 0).nextMatchId, at(repo, 1, 0).nextMatchSlot], [f.id, 'A']);
      expect([at(repo, 1, 1).nextMatchId, at(repo, 1, 1).nextMatchSlot], [f.id, 'B']);

      final before = repo.snapshot().toJson();
      final again = await svc.initializeBracket(tournamentId: '1', actor: org);
      expect([again.created, again.linked, again.byes], [0, 0, 0]);
      expect(repo.snapshot().toJson(), before);
    });

    test('a full tournament advances winners and declares the champion', () async {
      await svc.initializeBracket(tournamentId: '1', actor: org);
      final r1 = await finish(svc, repo, at(repo, 1, 0), '1');
      expect([r1.outcome, r1.action], ['applied', 'ADVANCED']);
      expect(at(repo, 2, 0).teamAId, '1');
      await finish(svc, repo, at(repo, 1, 1), '4');
      expect(at(repo, 2, 0).teamBId, '4');
      final fin = await finish(svc, repo, at(repo, 2, 0), '4');
      expect(fin.action, 'CHAMPION_DECLARED');
      expect(fin.championTeamId, '4');
      final t = (await repo.readTournament('1'))!;
      expect([t.championTeamId, t.progressionStatus], ['4', 'completed']);
      final champ = await svc.getChampion('1');
      expect([champ.declared, champ.champion!.name], [true, 'Team 4']);
      final progress = await svc.getProgress('1');
      expect(progress.progressionStatus, 'completed');
    });

    test('reconcile is idempotent: calling it again changes nothing', () async {
      await svc.initializeBracket(tournamentId: '1', actor: org);
      final m = at(repo, 1, 0);
      await finish(svc, repo, m, '1');
      final before = repo.snapshot().toJson();
      final again = await svc.reconcileMatch(tournamentId: '1', matchId: m.id, actor: org);
      expect(again.outcome, 'unchanged');
      expect(repo.snapshot().toJson(), before);
    });

    test('rejects matches that are not eligible or have an invalid result', () async {
      await svc.initializeBracket(tournamentId: '1', actor: org);
      final m = at(repo, 1, 0);
      await expectLater(svc.reconcileMatch(tournamentId: '1', matchId: m.id, actor: org), knockoutError('MATCH_NOT_ELIGIBLE'));
      setResult(repo, m.id, '1', scoreA: 1, scoreB: 1); // level, no decision
      await expectLater(svc.reconcileMatch(tournamentId: '1', matchId: m.id, actor: org), knockoutError('INVALID_RESULT'));
      setResult(repo, m.id, '1', scoreA: 1, scoreB: 1, decidedBy: 'penalties'); // level but decided on penalties
      expect((await svc.reconcileMatch(tournamentId: '1', matchId: m.id, actor: org)).outcome, 'applied');
      final other = at(repo, 1, 1);
      setResult(repo, other.id, '4', scoreA: 3, scoreB: 0); // winner contradicts the score
      await expectLater(svc.reconcileMatch(tournamentId: '1', matchId: other.id, actor: org), knockoutError('INVALID_RESULT'));
      setResult(repo, other.id, '4', scoreA: 3, scoreB: 0, decidedBy: 'awarded'); // ... unless awarded
      expect((await svc.reconcileMatch(tournamentId: '1', matchId: other.id, actor: org)).outcome, 'applied');
    });

    test('a correction before the next match starts re-routes the team', () async {
      await svc.initializeBracket(tournamentId: '1', actor: org);
      final m = at(repo, 1, 0);
      await finish(svc, repo, m, '1');
      final fix = await finish(svc, repo, m, '2');
      expect([fix.outcome, fix.action], ['applied', 'CORRECTED']);
      expect(at(repo, 2, 0).teamAId, '2');
    });

    test('a reopened match retracts the advanced team', () async {
      await svc.initializeBracket(tournamentId: '1', actor: org);
      final m = at(repo, 1, 0);
      await finish(svc, repo, m, '1');
      repo.patchMatch(m.id, (x) {
        x.status = MatchStatus.ongoing;
        x.resultStatus = ResultStatus.none;
        x.resultVersion += 1;
      });
      final r = await svc.reconcileMatch(tournamentId: '1', matchId: m.id, actor: org);
      expect(r.action, 'RETRACTED');
      expect(at(repo, 2, 0).teamAId, isNull);
    });

    test('a correction after the next match started is blocked, recorded and resolvable', () async {
      await svc.initializeBracket(tournamentId: '1', actor: org);
      final m = at(repo, 1, 0);
      await finish(svc, repo, m, '1');
      await finish(svc, repo, at(repo, 1, 1), '3');
      repo.patchMatch(at(repo, 2, 0).id, (f) => f.status = MatchStatus.ongoing);

      final before = repo.snapshot().toJson();
      final blocked = await finish(svc, repo, m, '2');
      expect(blocked.outcome, 'blocked');
      expect(blocked.affected!.first.matchId, at(repo, 2, 0).id);
      expect(blocked.affected!.first.direct, isTrue);
      final after = repo.snapshot().toJson();
      expect((after['matches'] as Map).values.map((x) => (x as Map)['teamAId']).toList(),
          (before['matches'] as Map).values.map((x) => (x as Map)['teamAId']).toList());
      final open = await svc.listConflicts(tournamentId: '1', actor: org);
      expect([open.length, open.first.status], [1, 'open']);

      final out = await svc.resolveConflict(tournamentId: '1', conflictId: blocked.conflictId!, resolution: 'reset_downstream', actor: org);
      expect([out.outcome, out.result.action], ['resolved', 'CORRECTED']);
      expect(at(repo, 2, 0).teamAId, '2');
      final done = await svc.listConflicts(tournamentId: '1', actor: org);
      expect([done.first.status, done.first.resolution], ['resolved', 'reset_downstream']);
      await expectLater(svc.resolveConflict(tournamentId: '1', conflictId: blocked.conflictId!, resolution: 'retry', actor: org), knockoutError('CONFLICT_CLOSED'));
    });

    test('permissions: signed-out, strangers, officials and admins', () async {
      await expectLater(svc.initializeBracket(tournamentId: '1'), knockoutError('UNAUTHENTICATED'));
      await expectLater(svc.initializeBracket(tournamentId: '1', actor: stranger), knockoutError('FORBIDDEN'));
      await expectLater(svc.initializeBracket(tournamentId: '1', actor: otherOrg), knockoutError('FORBIDDEN'));
      await svc.initializeBracket(tournamentId: '1', actor: official);
      await svc.initializeBracket(tournamentId: '1', actor: admin);
      await expectLater(svc.initializeBracket(tournamentId: '404', actor: org), knockoutError('NOT_FOUND'));
      await expectLater(svc.listConflicts(tournamentId: '1', actor: stranger), knockoutError('FORBIDDEN'));
    });

    test('officials cannot resolve conflicts (organizer/admin only)', () async {
      await svc.initializeBracket(tournamentId: '1', actor: org);
      await expectLater(svc.resolveConflict(tournamentId: '1', conflictId: '1', resolution: 'retry', actor: official), knockoutError('FORBIDDEN'));
      await expectLater(svc.resolveConflict(tournamentId: '1', conflictId: '1', resolution: 'nope', actor: org), knockoutError('BAD_REQUEST'));
      await expectLater(svc.resolveConflict(tournamentId: '1', conflictId: '1', resolution: 'retry', actor: org), knockoutError('NOT_FOUND'));
    });

    test('a failed write rolls everything back (no half-built bracket)', () async {
      for (final n in [0, 1, 2, 3]) {
        final r = seed(4);
        final s = KnockoutService(repo: r);
        final snap = r.snapshot().toJson();
        r.failAfterWrites(n);
        await expectLater(s.initializeBracket(tournamentId: '1', actor: org), throwsStateError);
        expect(r.snapshot().toJson(), snap, reason: 'rollback after $n writes');
      }
    });

    test('live signal is published after commit only', () async {
      var seen = 0;
      repo.bus.subscribe('1', (_) => seen++);
      repo.failAfterWrites(0);
      await expectLater(svc.initializeBracket(tournamentId: '1', actor: org), throwsStateError);
      expect(seen, 0);
      repo.stopFailing();
      await svc.initializeBracket(tournamentId: '1', actor: org);
      expect(seen, 1);
    });

    test('history is append-only, newest first and paginated', () async {
      await svc.initializeBracket(tournamentId: '1', actor: org);
      await finish(svc, repo, at(repo, 1, 0), '1');
      await finish(svc, repo, at(repo, 1, 1), '4');
      await finish(svc, repo, at(repo, 2, 0), '4');
      final all = await svc.getHistory('1');
      expect(all.entries.map((e) => e.action).toList(), ['CHAMPION_DECLARED', 'ADVANCED', 'ADVANCED']);
      expect(all.nextBefore, isNull);
      final p1 = await svc.getHistory('1', limit: 2);
      expect(p1.entries.length, 2);
      expect(p1.nextBefore, p1.entries.last.id);
      final p2 = await svc.getHistory('1', limit: 2, before: p1.nextBefore);
      expect(p2.entries.length, 1);
    });

    test('public read models never leak private fields', () async {
      await svc.initializeBracket(tournamentId: '1', actor: org);
      final json = (await svc.getBracket('1')).toJson().toString();
      expect(json.contains('organizer'), isFalse);
      expect(json.contains('officialIds'), isFalse);
      final round = await svc.getRound('1', 1);
      expect(round.round.matches.length, 2);
      await expectLater(svc.getRound('1', 9), knockoutError('NOT_FOUND'));
    });
  });

  group('byes', () {
    test('6 teams: two byes are placed apart and advance automatically', () async {
      final repo = seed(6);
      final svc = KnockoutService(repo: repo);
      final r = await svc.initializeBracket(tournamentId: '1', actor: org);
      expect([r.teamCount, r.bracketSize, r.byes, r.created], [6, 8, 2, 5]);
      expect(at(repo, 2, 0).teamAId, '5');
      expect(at(repo, 2, 1).teamAId, '6');
      expect(at(repo, 1, 0).isBye, isTrue);
      expect(at(repo, 1, 1).isBye, isFalse);
      final dto = await svc.getBracket('1');
      expect([dto.tournament.totalTeams, dto.tournament.byes], [6, 2]);
    });

    test('every supported team count (2-32) initializes with the right number of byes', () async {
      for (var n = 2; n <= 32; n++) {
        final repo = seed(n);
        final svc = KnockoutService(repo: repo);
        final r = await svc.initializeBracket(tournamentId: '1', actor: org);
        expect(r.bracketSize, bracketSize(n), reason: '$n teams');
        expect(r.byes, bracketSize(n) - n, reason: '$n teams');
        expect(repo.snapshot().matches.values.length, r.bracketSize - 1, reason: '$n teams');
      }
    });

    test('unsupported team counts are rejected', () async {
      final repo = seed(4);
      repo.patchMatch('1', (m) => m.teamBId = null);
      repo.patchMatch('2', (m) => m.teamBId = null);
      final st = repo.snapshot();
      st.registrations['1'] = [for (var i = 1; i <= 40; i++) '$i'];
      final svc = KnockoutService(repo: MemoryKnockoutRepo(st));
      await expectLater(svc.initializeBracket(tournamentId: '1', actor: org), knockoutError('UNSUPPORTED_BRACKET'));
    });
  });

  group('third place', () {
    test('semi-final losers meet in the third-place match', () async {
      final repo = seed(4);
      final svc = KnockoutService(repo: repo);
      final r = await svc.initializeBracket(tournamentId: '1', actor: org, thirdPlace: true);
      expect([r.thirdPlace, r.created], [true, 2]);
      final s0 = await finish(svc, repo, at(repo, 1, 0), '1');
      expect(s0.loserTeamId, '2');
      await finish(svc, repo, at(repo, 1, 1), '4');
      final tp = thirdPlaceMatch(repo);
      expect([tp.teamAId, tp.teamBId], ['2', '3']);
      await finish(svc, repo, tp, '3');
      final dto = await svc.getBracket('1');
      expect(dto.thirdPlace!.thirdPlaceTeam!.id, '3');
      expect(dto.tournament.hasThirdPlace, isTrue);
      final champ = await svc.getChampion('1');
      expect(champ.thirdPlace!.id, '3');
    });

    test('a corrected semi-final also corrects the third-place slot', () async {
      final repo = seed(4);
      final svc = KnockoutService(repo: repo);
      await svc.initializeBracket(tournamentId: '1', actor: org, thirdPlace: true);
      final m = at(repo, 1, 0);
      await finish(svc, repo, m, '1');
      await finish(svc, repo, m, '2');
      final tp = thirdPlaceMatch(repo);
      expect([at(repo, 2, 0).teamAId, tp.teamAId], ['2', '1']);
    });
  });
}
