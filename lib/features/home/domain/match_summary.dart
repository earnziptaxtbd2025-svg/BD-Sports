import 'sport.dart';

/// Schedule status of a match. No scores are modelled on purpose: the Live
/// Score Engine is Phase 2.
enum MatchStatus { scheduled, live, completed, postponed, cancelled, unknown }

class MatchSummary {
  const MatchSummary({
    required this.id,
    required this.sport,
    required this.teamA,
    required this.teamB,
    required this.startsAt,
    required this.tournamentName,
    this.tournamentId,
    this.teamALogoUrl,
    this.teamBLogoUrl,
    this.venue,
    this.status = MatchStatus.scheduled,
  });

  final String id;
  final Sport sport;
  final String teamA;
  final String teamB;

  /// UTC instant. Display converts to Bangladesh time.
  final DateTime startsAt;
  final String tournamentName;
  final String? tournamentId;
  final String? teamALogoUrl;
  final String? teamBLogoUrl;
  final String? venue;
  final MatchStatus status;
}
