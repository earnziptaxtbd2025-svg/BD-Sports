import 'package:bsp_knockout_core/bsp_knockout_core.dart';

import 'events.dart';
import 'models.dart';

/// Operations available inside one database transaction. Lock order used everywhere:
/// tournament -> match -> next match.
abstract class KnockoutTx {
  Future<TournamentRow?> lockTournament(String id);
  Future<MatchRow?> lockMatch(String id);
  Future<MatchRow?> getMatch(String id);
  Future<ConflictRow?> lockConflict(String id);
  Future<List<MatchRow>> listMatches(String tournamentId);
  Future<List<String>> listRegisteredTeams(String tournamentId);
  Future<void> setSlot(String matchId, String slot, String? teamId);
  Future<void> setMatchAdvanced(String matchId, String? winnerId, String? loserId);
  Future<void> setChampion(String tournamentId, String? teamId);
  Future<void> setTournamentProgress(String tournamentId, {required int currentRound, required String progressionStatus});
  Future<void> setBracketMeta(String id, BracketMeta meta);
  Future<void> markBye(String id, String teamId);
  Future<void> resetMatch(String id);
  Future<MatchRow> insertPlaceholderMatch(PlaceholderMatch p);

  /// Returns `false` when the same (match, result version, action) was already logged.
  Future<bool> insertLog(LogInput e);

  /// Records (or refreshes) the open conflict of the source match and returns its id.
  Future<String> recordConflict(ConflictInput c);
  Future<void> resolveConflicts(String matchId, {String resolution = 'auto', String? actorId});

  /// Live-update signal, delivered only after COMMIT.
  Future<void> notifyChanged(String tournamentId);
}

/// Storage contract. Implemented by [MemoryKnockoutRepo] (tests) and [PgKnockoutRepo] (PostgreSQL).
abstract class KnockoutRepository {
  KnockoutBus get bus;

  Future<T> withTransaction<T>(Future<T> Function(KnockoutTx tx) fn);

  Future<TournamentRow?> readTournament(String id);
  Future<BracketRaw?> readBracket(String id);
  Future<List<ConflictDto>> listConflicts(String tournamentId);
  Future<HistoryPageRaw> listProgressionLog(String tournamentId, {int limit = 100, int? before});
}
