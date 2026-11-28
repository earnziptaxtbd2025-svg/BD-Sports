import 'package:bsp_knockout_core/bsp_knockout_core.dart';

/// Human readable sentence for one progression history entry.
String describeHistory(HistoryEntryDto e) {
  final m = '${e.roundLabel} match ${e.matchNumber}';
  final to = e.toTeam?.name ?? 'A team';
  final from = e.fromTeam?.name ?? 'A team';
  final tgt = e.targetMatchNumber != null ? 'match ${e.targetMatchNumber}' : null;
  switch (e.action) {
    case 'ADVANCED':
      return '$to advanced from $m${tgt != null ? ' to $tgt' : ''}${e.loserTeam != null ? '; ${e.loserTeam!.name} moved to match ${e.loserTargetMatchNumber}' : ''}.';
    case 'CORRECTED':
      return 'Correction in $m: $to replaced $from${tgt != null ? ' in $tgt' : ''}.';
    case 'RETRACTED':
      return '$from was removed from ${tgt ?? 'the bracket'} because $m was reopened.';
    case 'CHAMPION_DECLARED':
      return '$to declared Champion.';
    case 'CHAMPION_CHANGED':
      return 'Champion changed from $from to $to after a Final correction.';
    case 'CHAMPION_REVOKED':
      return 'Champion title of $from withdrawn (Final reopened).';
    case 'RESULT_RESET':
      return 'Result of $m was archived and reset by the organizer.';
    default:
      return '${e.action} - $m';
  }
}
