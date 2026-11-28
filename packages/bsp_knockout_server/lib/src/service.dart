import 'package:bsp_knockout_core/bsp_knockout_core.dart';

import 'dto_builder.dart';
import 'models.dart';
import 'repository.dart';

bool _started(MatchRow m) => startedStatuses.contains(m.status);
List<String> _teamsIn(MatchRow m) => [if (m.teamAId != null) m.teamAId!, if (m.teamBId != null) m.teamBId!];
const int _maxChain = 8;

/// Admins, the tournament organizer and assigned officials may manage a tournament.
bool canManage(Actor? actor, TournamentRow t) {
  if (actor == null) return false;
  if (actor.role == 'admin') return true;
  if (eq(t.organizerId, actor.id)) return true;
  return t.officialIds.any((id) => eq(id, actor.id));
}

/// Destructive resolutions are limited to admins and the tournament organizer (not assigned officials).
bool canResolve(Actor? actor, TournamentRow t) => actor != null && (actor.role == 'admin' || eq(t.organizerId, actor.id));

/// Authoritative-result validation. The winner always comes from the stored match, never the client.
void validateResult(MatchRow m) {
  if (m.isBye) {
    final only = _teamsIn(m);
    if (only.length != 1) throw Err.invalidResult('A bye match must have exactly one team.');
    if (!eq(m.winnerTeamId, only.first)) throw Err.invalidResult('A bye must be won by its only team.');
    return;
  }
  if (m.teamAId == null || m.teamBId == null) {
    throw Err.invalidResult('Both participating teams must be known before a result can advance a team.');
  }
  if (m.winnerTeamId == null) throw Err.invalidResult('No winner has been recorded for this match.');
  if (!eq(m.winnerTeamId, m.teamAId) && !eq(m.winnerTeamId, m.teamBId)) {
    throw Err.invalidResult('The recorded winner did not play in this match.');
  }
  if (eq(m.teamAId, m.teamBId)) throw Err.invalidResult('A team cannot play against itself.');
  final a = m.scoreA;
  final b = m.scoreB;
  final decidedBy = m.decidedBy;
  if (decidedBy != null && !nonScoreDecisions.contains(decidedBy)) throw Err.invalidResult('Unknown result type "$decidedBy".');
  if (a != null && b != null) {
    if (a < 0 || b < 0) throw Err.invalidResult('Scores cannot be negative.');
    if (a == b) {
      if (decidedBy == null || !nonScoreDecisions.contains(decidedBy)) {
        throw Err.invalidResult('A knockout match cannot end level. Record how it was decided (extra time, penalties, walkover or awarded).');
      }
    } else {
      final leader = a > b ? m.teamAId : m.teamBId;
      if (!eq(leader, m.winnerTeamId) && (decidedBy == null || !scoreOverrideDecisions.contains(decidedBy))) {
        throw Err.invalidResult('The recorded winner does not match the score. Use walkover or awarded if the result was decided off the pitch.');
      }
    }
  }
}

String _whyNotEligible(MatchRow m) {
  if (m.status != MatchStatus.completed) return 'This match is ${m.status}. Only completed matches can advance a team.';
  if (m.resultStatus == ResultStatus.disputed) return 'The result is disputed. Resolve the dispute before a team can advance.';
  if (m.resultStatus != ResultStatus.confirmed) return 'The result is awaiting official confirmation.';
  return 'This match is not eligible for advancement.';
}

AffectedMatch _brief(MatchRow m, bool direct) => AffectedMatch(
      matchId: m.id,
      matchNumber: m.matchNumber,
      roundType: m.roundType,
      bracketPosition: m.bracketPosition,
      status: m.status,
      teamAId: m.teamAId,
      teamBId: m.teamBId,
      direct: direct,
    );

/// Result of reconciling one match with the bracket.
class ReconcileResult {
  const ReconcileResult({
    required this.outcome,
    this.action,
    required this.matchId,
    this.fromTeamId,
    this.toTeamId,
    this.targetMatchId,
    this.targetSlot,
    this.loserTeamId,
    this.loserTargetMatchId,
    this.championTeamId,
    this.reason,
    this.affected,
    this.conflictId,
  });

  /// `unchanged`, `applied` or `blocked`.
  final String outcome;
  final String? action;
  final String matchId;
  final String? fromTeamId;
  final String? toTeamId;
  final String? targetMatchId;
  final String? targetSlot;
  final String? loserTeamId;
  final String? loserTargetMatchId;
  final String? championTeamId;
  final String? reason;
  final List<AffectedMatch>? affected;
  final String? conflictId;

  bool get isBlocked => outcome == 'blocked';

  Json toJson() => {
        'outcome': outcome,
        if (action != null) 'action': action,
        'matchId': idOut(matchId),
        'fromTeamId': idOut(fromTeamId),
        'toTeamId': idOut(toTeamId),
        if (targetMatchId != null) 'targetMatchId': idOut(targetMatchId),
        if (targetSlot != null) 'targetSlot': targetSlot,
        if (loserTeamId != null) 'loserTeamId': idOut(loserTeamId),
        if (loserTargetMatchId != null) 'loserTargetMatchId': idOut(loserTargetMatchId),
        if (championTeamId != null) 'championTeamId': idOut(championTeamId),
        if (reason != null) 'reason': reason,
        if (affected != null) 'affected': affected!.map((a) => a.toJson()).toList(),
        if (conflictId != null) 'conflictId': idOut(conflictId),
      };
}

/// Result of [KnockoutService.initializeBracket].
class InitializeResult {
  const InitializeResult({
    required this.teamCount,
    required this.bracketSize,
    required this.rounds,
    required this.byes,
    required this.thirdPlace,
    required this.created,
    required this.linked,
  });

  final int teamCount;
  final int bracketSize;
  final int rounds;
  final int byes;
  final bool thirdPlace;
  final int created;
  final int linked;

  Json toJson() => {
        'teamCount': teamCount,
        'bracketSize': bracketSize,
        'rounds': rounds,
        'byes': byes,
        'thirdPlace': thirdPlace,
        'created': created,
        'linked': linked,
      };
}

/// Result of [KnockoutService.resolveConflict].
class ResolveResult {
  const ResolveResult({required this.outcome, required this.resolution, required this.result});

  /// `resolved` or `blocked`.
  final String outcome;
  final String resolution;
  final ReconcileResult result;

  Json toJson() => {'outcome': outcome, 'resolution': resolution, 'result': result.toJson()};
}

/// Round read model (`GET /rounds/:n`).
class RoundView {
  const RoundView({required this.tournament, required this.round});

  final TournamentDto tournament;
  final RoundDto round;

  Json toJson() => {'tournament': tournament.toJson(), 'round': round.toJson()};
}

class _Route {
  const _Route(this.kind, this.targetId, this.slot, this.prev, this.desired);

  final String kind; // 'winner' | 'loser'
  final String targetId;
  final String slot;
  final String? prev;
  final String? desired;
}

class _Blocked {
  const _Blocked(this.route, this.target);

  final _Route route;
  final MatchRow target;
}

/// A first-round position: an existing fixture, or a bye team that still needs a fixture.
class _Placed {
  const _Placed.fixture(this.row) : byeTeam = null;
  const _Placed.bye(this.byeTeam) : row = null;

  final MatchRow? row;
  final String? byeTeam;
}

int _numericCompare(String a, String b) {
  final x = int.tryParse(a);
  final y = int.tryParse(b);
  if (x != null && y != null) return x.compareTo(y);
  return a.compareTo(b);
}

/// The knockout engine: advancement, byes, corrections, conflict resolution, champion, read models.
/// Transport-agnostic; HTTP lives in `handlers.dart`.
class KnockoutService {
  KnockoutService({required this.repo});

  final KnockoutRepository repo;

  Future<T> _run<T>(Future<T> Function(KnockoutTx tx) fn, KnockoutTx? tx) => tx != null ? fn(tx) : repo.withTransaction<T>(fn);

  Future<TournamentRow> _authorize(KnockoutTx tx, String tournamentId, Actor? actor) async {
    if (actor == null) throw Err.unauthenticated();
    final t = await tx.lockTournament(tournamentId); // lock order: tournament -> match -> next match
    if (t == null) throw Err.notFound('Tournament');
    if (!canManage(actor, t)) throw Err.forbidden();
    if (t.tournamentType != knockoutType) throw Err.notKnockout('This tournament is not a knockout tournament.');
    return t;
  }

  Future<void> _refreshState(KnockoutTx tx, String tournamentId) async {
    final ms = (await tx.listMatches(tournamentId)).where((m) => m.roundNumber != null).toList();
    if (ms.isEmpty) return;
    String? champion;
    for (final m in ms) {
      if (m.roundType == 'FINAL') {
        champion = m.advancedTeamId;
        break;
      }
    }
    final open = ms.where((m) => m.status != MatchStatus.completed).toList();
    final currentRound = open.isNotEmpty
        ? open.map((m) => m.roundNumber!).reduce((a, b) => a < b ? a : b)
        : ms.map((m) => m.roundNumber!).reduce((a, b) => a > b ? a : b);
    final progressionStatus = champion != null
        ? ProgressionStatus.completed
        : (ms.any((m) => (m.advancedTeamId != null && !m.isBye) || (_started(m) && !m.isBye)) ? ProgressionStatus.inProgress : ProgressionStatus.notStarted);
    await tx.setTournamentProgress(tournamentId, currentRound: currentRound, progressionStatus: progressionStatus);
  }

  /// Core reconciliation of one match with the bracket. Runs inside an open transaction with the tournament row locked.
  /// Handles winner route, loser route (third place), Final/champion, byes, corrections, reopen and blocked changes.
  Future<ReconcileResult> _reconcileCore(KnockoutTx tx, TournamentRow t, MatchRow m, Actor? actor, {String resolution = 'auto'}) async {
    final tournamentId = t.id;
    if (m.roundNumber == null) throw Err.notKnockout('This match is not part of the knockout bracket.');
    final isFinal = m.roundType == 'FINAL';
    final terminal = isFinal || m.roundType == 'THIRD_PLACE';
    if (!terminal && m.nextMatchId == null) throw Err.notInitialized('The bracket has not been initialized for this match.');

    final prevW = m.advancedTeamId;
    final prevL = m.loserAdvancedTeamId;
    final eligible = m.status == MatchStatus.completed && m.resultStatus == ResultStatus.confirmed;
    if (!eligible && prevW == null && prevL == null) throw Err.notEligible(_whyNotEligible(m));
    if (eligible) validateResult(m);
    final desiredW = eligible ? m.winnerTeamId : null;
    final String? desiredL = (eligible && !m.isBye && m.loserNextMatchId != null) ? (eq(m.winnerTeamId, m.teamAId) ? m.teamBId : m.teamAId) : null;
    if (!diff(prevW, desiredW) && !diff(prevL, desiredL)) {
      return ReconcileResult(outcome: 'unchanged', matchId: m.id, fromTeamId: prevW, toTeamId: desiredW);
    }

    final routes = <_Route>[];
    if (!terminal) routes.add(_Route('winner', m.nextMatchId!, m.nextMatchSlot!, prevW, desiredW));
    if (m.loserNextMatchId != null) routes.add(_Route('loser', m.loserNextMatchId!, m.loserNextMatchSlot!, prevL, desiredL));

    final blocked = <_Blocked>[];
    final writes = <_Route>[];
    for (final r in routes.where((x) => diff(x.prev, x.desired))) {
      final target = await tx.lockMatch(r.targetId);
      if (target == null || !eq(target.tournamentId, tournamentId)) {
        throw Err.slotConflict('The next-round match is missing or belongs to another tournament.');
      }
      final occupant = target.teamAt(r.slot);
      final other = target.teamAt(r.slot == 'A' ? 'B' : 'A');
      if (occupant != null && !eq(occupant, r.prev)) {
        throw Err.slotConflict('The bracket slot already holds a different team. Manual review is required.');
      }
      if (_started(target)) {
        blocked.add(_Blocked(r, target));
        continue;
      }
      if (r.desired != null && eq(other, r.desired)) throw Err.slotConflict('That team already occupies the other slot of the next match.');
      writes.add(r);
    }
    if (isFinal && diff(prevW, desiredW) && desiredW != null && t.championTeamId != null && !eq(t.championTeamId, prevW)) {
      throw Err.championConflict('A different champion is already recorded for this tournament.');
    }

    if (blocked.isNotEmpty) {
      final affected = <AffectedMatch>[];
      for (final b in blocked) {
        affected.add(_brief(b.target, true));
        MatchRow? cur = b.target;
        for (var i = 0; i < _maxChain && cur != null && cur.nextMatchId != null; i++) {
          cur = await tx.getMatch(cur.nextMatchId!);
          if (cur != null && (eq(cur.teamAId, b.route.prev) || eq(cur.teamBId, b.route.prev))) affected.add(_brief(cur, false));
        }
      }
      final reason =
          'Match ${m.matchNumber} was changed after its result advanced a team, but a later match has already started. Review the affected matches, then retry or reset them.';
      final conflictId = await tx.recordConflict(ConflictInput(
        tournamentId: tournamentId,
        sourceMatchId: m.id,
        resultVersion: m.resultVersion,
        previousTeamId: prevW,
        expectedTeamId: desiredW,
        affected: affected,
        reason: reason,
      ));
      await tx.notifyChanged(tournamentId);
      return ReconcileResult(outcome: 'blocked', matchId: m.id, fromTeamId: prevW, toTeamId: desiredW, reason: reason, affected: affected, conflictId: conflictId);
    }

    for (final r in writes) {
      await tx.setSlot(r.targetId, r.slot, r.desired);
    }
    if (isFinal) {
      if (desiredW != null) {
        await tx.setChampion(tournamentId, desiredW);
      } else if (eq(t.championTeamId, prevW)) {
        await tx.setChampion(tournamentId, null);
      }
    }
    await tx.setMatchAdvanced(m.id, desiredW, desiredL);

    final step = desiredW == null ? ProgressionAction.retracted : (prevW == null ? ProgressionAction.advanced : ProgressionAction.corrected);
    final action = isFinal
        ? const {
            ProgressionAction.retracted: ProgressionAction.championRevoked,
            ProgressionAction.advanced: ProgressionAction.championDeclared,
            ProgressionAction.corrected: ProgressionAction.championChanged,
          }[step]!
        : step;
    _Route? winnerRoute;
    _Route? loserRoute;
    for (final r in routes) {
      if (r.kind == 'winner') winnerRoute = r;
      if (r.kind == 'loser') loserRoute = r;
    }
    final logged = await tx.insertLog(LogInput(
      tournamentId: tournamentId,
      matchId: m.id,
      resultVersion: m.resultVersion,
      action: action,
      fromTeamId: prevW,
      toTeamId: desiredW,
      targetMatchId: winnerRoute?.targetId,
      targetSlot: winnerRoute?.slot,
      loserTeamId: loserRoute != null ? (desiredL ?? prevL) : null,
      loserTargetMatchId: loserRoute?.targetId,
      actorId: actor?.id,
    ));
    if (!logged) {
      throw Err.stale('This result version was already processed. Increase the match result version when a result is corrected or reopened.');
    }
    await tx.resolveConflicts(m.id, resolution: resolution, actorId: actor?.id);
    await _refreshState(tx, tournamentId);
    await tx.notifyChanged(tournamentId);
    return ReconcileResult(
      outcome: 'applied',
      action: action,
      matchId: m.id,
      fromTeamId: prevW,
      toTeamId: desiredW,
      targetMatchId: winnerRoute?.targetId,
      targetSlot: winnerRoute?.slot,
      loserTeamId: loserRoute != null ? desiredL : null,
      loserTargetMatchId: loserRoute?.targetId,
      championTeamId: isFinal ? desiredW : null,
    );
  }

  /// Link the fixtures produced by Step 1.8 into a bracket. Supports 2-32 teams (byes) and an optional
  /// third-place match. Idempotent.
  Future<InitializeResult> initializeBracket({required String tournamentId, Actor? actor, bool thirdPlace = false, KnockoutTx? tx}) {
    return _run<InitializeResult>((tx) async {
      final t = await _authorize(tx, tournamentId, actor);
      final all = await tx.listMatches(tournamentId);
      final numbered = all.any((m) => m.roundNumber != null);
      final first = numbered ? all.where((m) => m.roundNumber == 1).toList() : List<MatchRow>.of(all);
      if (first.isEmpty) throw Err.notInitialized('No fixtures exist for this tournament. Generate fixtures first.');
      if (first.any((m) => _teamsIn(m).isEmpty)) throw Err.unsupported('A first-round fixture has no teams.');

      final registered = await tx.listRegisteredTeams(tournamentId);
      final used = <String>[];
      for (final m in first) {
        for (final id in _teamsIn(m)) {
          if (!used.any((u) => eq(u, id))) used.add(id);
        }
      }
      final missing = registered.where((id) => !used.any((u) => eq(u, id))).toList();
      final teamCount = used.length + missing.length;
      if (!isSupportedTeamCount(teamCount)) {
        throw Err.unsupported('$teamCount teams cannot be placed. Supported: $minTeams to $maxTeams teams.');
      }
      final size = bracketSize(teamCount);
      final slots = size ~/ 2;
      bool isByeRow(MatchRow m) => m.isBye || _teamsIn(m).length == 1;
      final byeExisting = first.where(isByeRow).toList();
      final real = first.where((m) => !isByeRow(m)).toList();
      if (real.length + byeExisting.length + missing.length != slots) {
        throw Err.unsupported(
            'Round-one fixtures (${first.length}) do not fit $teamCount teams. A $size-slot bracket needs $slots first-round slots; register every team (Step 1.7) so byes can be assigned.');
      }
      final wantThird = thirdPlace || all.any((m) => m.roundType == 'THIRD_PLACE');
      if (wantThird && size < 4) throw Err.unsupported('A third-place match needs at least 4 teams.');

      // ---- first-round positions (persisted once; byes are spread by bit-reversal order) ----
      final placed = <int, _Placed>{};
      if (first.every((m) => m.bracketPosition != null)) {
        final sorted = List<MatchRow>.of(first)..sort((a, b) => a.bracketPosition!.compareTo(b.bracketPosition!));
        for (var i = 0; i < sorted.length; i++) {
          if (sorted[i].bracketPosition != i) throw Err.slotConflict('Existing bracket positions are not contiguous.');
          placed[i] = _Placed.fixture(sorted[i]);
        }
      } else {
        final byeCount = byeExisting.length + missing.length;
        final byePos = byeOrder(slots).take(byeCount).toList()..sort();
        final realPos = [for (var p = 0; p < slots; p++) if (!byePos.contains(p)) p];
        int byNo(MatchRow a, MatchRow b) {
          final c = (a.matchNumber ?? 0).compareTo(b.matchNumber ?? 0);
          return c != 0 ? c : _numericCompare(a.id, b.id);
        }

        final realSorted = List<MatchRow>.of(real)..sort(byNo);
        for (var i = 0; i < realSorted.length; i++) {
          placed[realPos[i]] = _Placed.fixture(realSorted[i]);
        }
        final byeSorted = List<MatchRow>.of(byeExisting)..sort(byNo);
        for (var i = 0; i < byeSorted.length; i++) {
          placed[byePos[i]] = _Placed.fixture(byeSorted[i]);
        }
        for (var i = 0; i < missing.length; i++) {
          placed[byePos[byeExisting.length + i]] = _Placed.bye(missing[i]);
        }
      }

      final skeleton = buildSkeleton(size, thirdPlace: wantThird);
      String key(int r, int p) => '$r:$p';
      final byKey = <String, MatchRow>{};
      var maxNo = 0;
      for (final m in all) {
        final n = m.matchNumber ?? 0;
        if (n > maxNo) maxNo = n;
      }
      var created = 0;
      final r1Type = skeleton.firstWhere((s) => s.roundNumber == 1).roundType;
      final positions = placed.keys.toList()..sort();
      for (final p in positions) {
        final entry = placed[p]!;
        if (entry.byeTeam == null) {
          byKey[key(1, p)] = entry.row!;
          continue;
        }
        byKey[key(1, p)] = await tx.insertPlaceholderMatch(PlaceholderMatch(
          tournamentId: tournamentId,
          roundNumber: 1,
          roundType: r1Type,
          bracketPosition: p,
          matchNumber: ++maxNo,
          teamAId: entry.byeTeam,
        ));
        created++;
      }
      for (final m in all) {
        if ((m.roundNumber ?? 0) > 1) byKey[key(m.roundNumber!, m.bracketPosition ?? -1)] = m;
      }
      for (final s in skeleton) {
        if (byKey.containsKey(key(s.roundNumber, s.bracketPosition))) continue;
        byKey[key(s.roundNumber, s.bracketPosition)] = await tx.insertPlaceholderMatch(PlaceholderMatch(
          tournamentId: tournamentId,
          roundNumber: s.roundNumber,
          roundType: s.roundType,
          bracketPosition: s.bracketPosition,
          matchNumber: ++maxNo,
        ));
        created++;
      }

      var linked = 0;
      for (final s in skeleton) {
        final m = byKey[key(s.roundNumber, s.bracketPosition)]!;
        final String? wantNext = s.nextRoundNumber != null ? byKey[key(s.nextRoundNumber!, s.nextPosition!)]!.id : null;
        final String? wantLoser = s.loserNextRoundNumber != null ? byKey[key(s.loserNextRoundNumber!, s.loserNextPosition!)]!.id : null;
        if (m.nextMatchId != null && !same(m.nextMatchId, wantNext)) {
          throw Err.slotConflict('This bracket is already linked differently. Refusing to relink.');
        }
        if (m.loserNextMatchId != null && wantLoser != null && !same(m.loserNextMatchId, wantLoser)) {
          throw Err.slotConflict('This bracket is already linked differently. Refusing to relink.');
        }
        final ok = m.roundNumber == s.roundNumber &&
            m.roundType == s.roundType &&
            same(m.bracketPosition, s.bracketPosition) &&
            same(m.nextMatchId, wantNext) &&
            m.nextMatchSlot == s.nextSlot &&
            same(m.loserNextMatchId, wantLoser) &&
            m.loserNextMatchSlot == s.loserNextSlot;
        if (!ok) {
          await tx.setBracketMeta(
            m.id,
            BracketMeta(
              roundNumber: s.roundNumber,
              roundType: s.roundType,
              bracketPosition: s.bracketPosition,
              nextMatchId: wantNext,
              nextMatchSlot: s.nextSlot,
              loserNextMatchId: wantLoser,
              loserNextMatchSlot: s.loserNextSlot,
            ),
          );
          linked++;
        }
      }

      // ---- byes: mark and advance their only team (same code path as a normal result) ----
      var byes = 0;
      final byePositions = [
        for (final e in placed.entries)
          if (e.value.byeTeam != null || isByeRow(e.value.row!)) e.key
      ]..sort();
      for (final p in byePositions) {
        var m = (await tx.lockMatch(byKey[key(1, p)]!.id))!;
        if (!m.isBye) {
          await tx.markBye(m.id, _teamsIn(m).first);
          m = (await tx.lockMatch(m.id))!;
        }
        if (m.advancedTeamId == null) await _reconcileCore(tx, t, m, actor);
        byes++;
      }
      await _refreshState(tx, tournamentId);
      if (created > 0 || linked > 0 || byes > 0) await tx.notifyChanged(tournamentId);
      return InitializeResult(
        teamCount: teamCount,
        bracketSize: size,
        rounds: log2OfPowerOfTwo(size),
        byes: byes,
        thirdPlace: wantThird,
        created: created,
        linked: linked,
      );
    }, tx);
  }

  /// Reconcile the bracket with the match's stored, authoritative result.
  /// Handles first confirmation, retries, corrections and reopen/dispute. Safe to call any number of times.
  /// Pass [tx] to join the Match Management transaction that saved the result.
  Future<ReconcileResult> reconcileMatch({required String tournamentId, required String matchId, Actor? actor, KnockoutTx? tx}) {
    return _run<ReconcileResult>((tx) async {
      final t = await _authorize(tx, tournamentId, actor);
      final m = await tx.lockMatch(matchId);
      if (m == null || !eq(m.tournamentId, tournamentId)) throw Err.notFound('Match in this tournament');
      return _reconcileCore(tx, t, m, actor);
    }, tx);
  }

  /// Explicitly archive and clear a started/completed match and everything it fed (organizer-authorised only).
  Future<void> _resetResult(KnockoutTx tx, TournamentRow t, MatchRow x, Actor? actor, [int depth = 0]) async {
    if (depth > _maxChain) throw Err.slotConflict('The bracket chain is too deep to reset safely.');
    final routes = <({String targetId, String slot, String team})>[];
    if (x.advancedTeamId != null && x.nextMatchId != null) {
      routes.add((targetId: x.nextMatchId!, slot: x.nextMatchSlot!, team: x.advancedTeamId!));
    }
    if (x.loserAdvancedTeamId != null && x.loserNextMatchId != null) {
      routes.add((targetId: x.loserNextMatchId!, slot: x.loserNextMatchSlot!, team: x.loserAdvancedTeamId!));
    }
    for (final r in routes) {
      var target = await tx.lockMatch(r.targetId);
      if (target != null && _started(target)) await _resetResult(tx, t, target, actor, depth + 1);
      target = await tx.lockMatch(r.targetId);
      if (target != null && eq(target.teamAt(r.slot), r.team)) await tx.setSlot(target.id, r.slot, null);
    }
    if (x.roundType == 'FINAL' && x.advancedTeamId != null && eq(t.championTeamId, x.advancedTeamId)) await tx.setChampion(t.id, null);
    final logged = await tx.insertLog(LogInput(
      tournamentId: t.id,
      matchId: x.id,
      resultVersion: x.resultVersion,
      action: ProgressionAction.resultReset,
      fromTeamId: x.advancedTeamId,
      actorId: actor?.id,
      details: {
        'status': x.status,
        'scoreA': x.scoreA,
        'scoreB': x.scoreB,
        'decidedBy': x.decidedBy,
        'winnerTeamId': x.winnerTeamId,
        'teamAId': x.teamAId,
        'teamBId': x.teamBId,
        'resultStatus': x.resultStatus,
      },
    ));
    if (!logged) throw Err.stale('This match was already reset at this result version.');
    await tx.resetMatch(x.id);
  }

  /// Authorised resolution of a blocked correction: `retry` re-runs it, `reset_downstream` archives and clears
  /// affected started matches first.
  Future<ResolveResult> resolveConflict({required String tournamentId, required String conflictId, required String? resolution, Actor? actor, KnockoutTx? tx}) {
    return _run<ResolveResult>((tx) async {
      final t = await _authorize(tx, tournamentId, actor);
      if (!canResolve(actor, t)) throw Err.forbidden();
      final res = resolution;
      if (res == null || (res != 'retry' && res != 'reset_downstream')) throw Err.badRequest('Resolution must be "retry" or "reset_downstream".');
      final c = await tx.lockConflict(conflictId);
      if (c == null || !eq(c.tournamentId, tournamentId)) throw Err.notFound('Conflict');
      if (c.status != 'open') throw Err.conflictClosed('This conflict has already been resolved.');
      if (res == 'reset_downstream') {
        for (final a in c.affected.where((x) => x.direct)) {
          final x = await tx.lockMatch(a.matchId);
          if (x != null && eq(x.tournamentId, tournamentId) && _started(x)) await _resetResult(tx, t, x, actor);
        }
      }
      final m = await tx.lockMatch(c.sourceMatchId);
      if (m == null) throw Err.notFound('Match in this tournament');
      final result = await _reconcileCore(tx, t, m, actor, resolution: res);
      if (result.outcome == 'unchanged') await tx.resolveConflicts(m.id, resolution: res, actorId: actor?.id);
      await tx.notifyChanged(tournamentId);
      return ResolveResult(outcome: result.outcome == 'blocked' ? 'blocked' : 'resolved', resolution: res, result: result);
    }, tx);
  }

  // ---------------- read models (public-safe) ----------------

  Future<BracketRaw> _loadBracket(String tournamentId) async {
    final raw = await repo.readBracket(tournamentId);
    if (raw == null) throw Err.notFound('Tournament');
    return raw;
  }

  Future<BracketDto> getBracket(String tournamentId) async => buildBracketDto(await _loadBracket(tournamentId));

  Future<RoundView> getRound(String tournamentId, int roundNumber) async {
    final dto = await getBracket(tournamentId);
    for (final r in dto.rounds) {
      if (r.roundNumber == roundNumber) return RoundView(tournament: dto.tournament, round: r);
    }
    throw Err.notFound('Round');
  }

  Future<ProgressDto> getProgress(String tournamentId) async {
    final d = await getBracket(tournamentId);
    return ProgressDto(
      state: d.state,
      progressionStatus: d.tournament.progressionStatus,
      currentRound: d.tournament.currentRound,
      currentRoundLabel: d.tournament.currentRoundLabel,
      totalTeams: d.tournament.totalTeams,
      byes: d.tournament.byes,
      stats: d.stats,
      rounds: d.rounds
          .map((r) => RoundProgressDto(roundNumber: r.roundNumber, label: r.label, totalMatches: r.totalMatches, completedMatches: r.completedMatches))
          .toList(),
    );
  }

  Future<ChampionDto> getChampion(String tournamentId) async {
    final d = await getBracket(tournamentId);
    MatchDto? finalMatch;
    for (final r in d.rounds) {
      if (r.isFinal && r.matches.isNotEmpty) {
        finalMatch = r.matches.first;
        break;
      }
    }
    return ChampionDto(
      declared: d.tournament.championDeclared,
      champion: d.tournament.champion,
      thirdPlace: d.thirdPlace?.thirdPlaceTeam,
      finalMatch: finalMatch == null
          ? null
          : FinalSummaryDto(
              id: finalMatch.id,
              scoreA: finalMatch.scoreA,
              scoreB: finalMatch.scoreB,
              teamA: finalMatch.teamA,
              teamB: finalMatch.teamB,
              decidedBy: finalMatch.decidedBy,
            ),
    );
  }

  /// Complete, append-only progression history, newest first. Cursor = [before] (id of the last entry received).
  Future<HistoryPageDto> getHistory(String tournamentId, {int? limit, int? before}) async {
    if (await repo.readTournament(tournamentId) == null) throw Err.notFound('Tournament');
    final raw = limit ?? 100;
    final lim = (raw == 0 ? 100 : raw).clamp(1, 200).toInt();
    final page = await repo.listProgressionLog(tournamentId, limit: lim + 1, before: before);
    final entries = page.rows.take(lim).map((r) => buildHistoryEntry(r, page.teams)).toList();
    return HistoryPageDto(entries: entries, nextBefore: page.rows.length > lim ? entries.last.id : null);
  }

  Future<List<ConflictDto>> listConflicts({required String tournamentId, Actor? actor}) async {
    if (actor == null) throw Err.unauthenticated();
    final t = await repo.readTournament(tournamentId);
    if (t == null) throw Err.notFound('Tournament');
    if (!canManage(actor, t)) throw Err.forbidden();
    return repo.listConflicts(tournamentId);
  }
}
