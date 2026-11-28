import 'package:sqlite3/sqlite3.dart';

import 'auth.dart';
import 'db.dart';
import 'engine.dart';
import 'errors.dart';
import 'repository.dart' as repo;
import 'standings_service.dart';

const Set<String> _allowedInputKeys = {'homeGoals', 'awayGoals'};
const Set<String> _revertStatuses = {'scheduled', 'postponed', 'cancelled'};
const Set<String> _writableMatchStates = {'scheduled', 'in_progress', 'completed'};

/// The two goal counts of a validated result.
typedef ResultInput = ({int homeGoals, int awayGoals});

/// Validate client input. Only the two goal counts are accepted; points, wins, GD etc. are always
/// derived on the server, so any attempt to send them is rejected rather than ignored.
ResultInput parseResultInput(Object? body) {
  if (body is! Map) {
    throw Errors.validation(
        'Request body must be a JSON object with homeGoals and awayGoals.');
  }
  final extra = body.keys.where((k) => !_allowedInputKeys.contains(k)).toList();
  if (extra.isNotEmpty) {
    throw Errors.validation(
        'Only homeGoals and awayGoals can be submitted. Standings are calculated by the server.',
        {'rejectedFields': extra});
  }
  final homeGoals = body['homeGoals'];
  final awayGoals = body['awayGoals'];
  if (!isValidGoals(homeGoals) || !isValidGoals(awayGoals)) {
    throw Errors.invalidResult('Goals must be whole numbers between 0 and $maxGoals.');
  }
  return (homeGoals: goalsToInt(homeGoals!), awayGoals: goalsToInt(awayGoals!));
}

({Map<String, Object?> match, Map<String, Object?> tournament}) _loadMatchForWrite(
    Database db, Actor? actor, int matchId) {
  assertCanWriteResults(actor); // reject ordinary users before revealing anything about the match
  final match = repo.getMatch(db, matchId);
  if (match == null) throw Errors.matchNotFound(matchId);
  final tournament = repo.getTournament(db, match['tournament_id'] as int)!;
  assertCanManageTournament(actor, tournament);
  return (match: match, tournament: tournament);
}

/// Outcome of [submitResult].
class SubmitResultOutput {
  const SubmitResultOutput({
    required this.matchId,
    required this.tournamentId,
    required this.homeGoals,
    required this.awayGoals,
    required this.unchanged,
    required this.standings,
  });

  final int matchId;
  final int tournamentId;
  final int homeGoals;
  final int awayGoals;
  final bool unchanged;
  final StandingsPayload standings;

  Map<String, Object?> toJson({String? Function(int teamId)? teamUrl}) => {
        'matchId': matchId,
        'tournamentId': tournamentId,
        'result': {'homeGoals': homeGoals, 'awayGoals': awayGoals},
        'unchanged': unchanged,
        'standings': standings.toJson(teamUrl: teamUrl),
      };
}

/// Outcome of [revertResult].
class RevertResultOutput {
  const RevertResultOutput({
    required this.matchId,
    required this.tournamentId,
    required this.status,
    required this.standings,
  });

  final int matchId;
  final int tournamentId;
  final String status;
  final StandingsPayload standings;

  Map<String, Object?> toJson({String? Function(int teamId)? teamUrl}) => {
        'matchId': matchId,
        'tournamentId': tournamentId,
        'status': status,
        'standings': standings.toJson(teamUrl: teamUrl),
      };
}

/// Submit or correct a final football result. Validates, stores the result, marks the match
/// completed and recalculates standings in ONE transaction: either everything is saved or nothing is.
/// Submitting the identical result again is a safe no-op (`unchanged: true`).
SubmitResultOutput submitResult(Database db, Actor? actor, int matchId, Object? body,
    {DateTime? now}) {
  assertCanWriteResults(actor);
  final input = parseResultInput(body);
  final at = now ?? DateTime.now();

  return transaction(db, () {
    final (:match, :tournament) = _loadMatchForWrite(db, actor, matchId);

    if (tournament['sport'] != 'football' || match['sport'] != 'football') {
      throw Errors.invalidMatch('Only football matches can be scored here.');
    }
    if (!_writableMatchStates.contains(match['status'])) {
      throw Errors.invalidMatch(
          'A ${match['status']} match cannot receive a result. Reschedule it first.');
    }
    final tournamentId = match['tournament_id'] as int;
    for (final teamId in [match['home_team_id'] as int, match['away_team_id'] as int]) {
      final reg = repo.getRegistration(db, tournamentId, teamId);
      if (reg == null || reg['status'] != 'approved') {
        throw Errors.invalidMatch(
            'Both teams must be approved participants of this tournament.', {'teamId': teamId});
      }
    }

    final existing = repo.getResult(db, matchId);
    final unchanged = existing != null &&
        existing['is_final'] == 1 &&
        existing['home_goals'] == input.homeGoals &&
        existing['away_goals'] == input.awayGoals &&
        match['status'] == 'completed';

    if (!unchanged) {
      repo.upsertResult(db,
          matchId: matchId,
          homeGoals: input.homeGoals,
          awayGoals: input.awayGoals,
          recordedBy: actor!.id,
          now: isoMillis(at));
      repo.setMatchStatus(db, matchId, 'completed');
    }
    // Recalculate even when unchanged: cheap, and heals any externally-invalidated snapshot.
    final standings = recalculateTournament(db, tournamentId, now: at);
    return SubmitResultOutput(
      matchId: matchId,
      tournamentId: tournamentId,
      homeGoals: input.homeGoals,
      awayGoals: input.awayGoals,
      unchanged: unchanged,
      standings: standings,
    );
  });
}

/// Cancel/revert an official result. The result row is removed and the match is moved back to
/// `scheduled` (default), `postponed` or `cancelled`; its contribution disappears on recalculation.
RevertResultOutput revertResult(Database db, Actor? actor, int matchId,
    [Object? body, DateTime? now]) {
  assertCanWriteResults(actor);
  final requested = body is Map ? (body['status'] ?? 'scheduled') : 'scheduled';
  if (requested is! String || !_revertStatuses.contains(requested)) {
    throw Errors.validation('status must be one of: scheduled, postponed, cancelled.');
  }
  final status = requested;
  final at = now ?? DateTime.now();

  return transaction(db, () {
    final (:match, tournament: _) = _loadMatchForWrite(db, actor, matchId);
    final hadResult = repo.getResult(db, matchId) != null || match['status'] == 'completed';
    if (!hadResult) {
      throw Errors.invalidMatch('This match has no official result to revert.');
    }
    repo.deleteResult(db, matchId);
    repo.setMatchStatus(db, matchId, status);
    final tournamentId = match['tournament_id'] as int;
    final standings = recalculateTournament(db, tournamentId, now: at);
    return RevertResultOutput(
        matchId: matchId, tournamentId: tournamentId, status: status, standings: standings);
  });
}
