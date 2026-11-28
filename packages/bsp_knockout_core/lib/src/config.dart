/// Match status vocabulary of Step 1.9 (Match Management). Single place to adapt Step 1.12.
abstract final class MatchStatus {
  static const String upcoming = 'upcoming';
  static const String scheduled = 'scheduled';
  static const String ongoing = 'ongoing';
  static const String completed = 'completed';
}

/// Result-confirmation workflow values (Step 1.9). Only [confirmed] can advance a team.
abstract final class ResultStatus {
  static const String none = 'none';
  static const String pending = 'pending';
  static const String confirmed = 'confirmed';
  static const String disputed = 'disputed';
}

/// Tournament type that owns a knockout bracket.
const String knockoutType = 'knockout';

/// A match in one of these statuses has "started": its participants may no longer be rewritten silently.
const List<String> startedStatuses = [MatchStatus.ongoing, MatchStatus.completed];

/// A level score is only a valid knockout result when decided in one of these ways.
const List<String> nonScoreDecisions = ['penalties', 'extra_time', 'walkover', 'awarded'];

/// Decisions where the winner may differ from the score leader.
const List<String> scoreOverrideDecisions = ['walkover', 'awarded'];

/// PostgreSQL LISTEN/NOTIFY channel for live updates.
const String changeChannel = 'knockout_changed';

/// Progression status values stored on the tournament.
abstract final class ProgressionStatus {
  static const String notStarted = 'not_started';
  static const String inProgress = 'in_progress';
  static const String completed = 'completed';
}

/// Actions written to the append-only progression log.
abstract final class ProgressionAction {
  static const String advanced = 'ADVANCED';
  static const String corrected = 'CORRECTED';
  static const String retracted = 'RETRACTED';
  static const String championDeclared = 'CHAMPION_DECLARED';
  static const String championChanged = 'CHAMPION_CHANGED';
  static const String championRevoked = 'CHAMPION_REVOKED';
  static const String resultReset = 'RESULT_RESET';
}
