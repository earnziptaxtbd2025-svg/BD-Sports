import 'package:flutter/material.dart' show TimeOfDay;
import 'match_models.dart';

enum MatchError {
  sameTeam,
  teamRequired,
  teamNotApproved,
  roundRequired,
  invalidDate,
  invalidTime,
  endBeforeStart,
  invalidCoordinates,
  invalidMapUrl,
  invalidScore,
  invalidOvers,
  invalidWickets,
  missingWinner,
  drawWithWinner,
  winnerNotParticipant,
  winnerMismatch,
  invalidReport,
  statusTransition,
  resultRequired,
  notAuthorized,
  matchNotFound,
  noApprovedTeams,
  conflict,
}

enum MatchWarning { beforeTournamentStart, afterTournamentEnd, tournamentClosed }

class Validation {
  const Validation(this.errors, [this.warnings = const []]);
  final List<MatchError> errors;
  final List<MatchWarning> warnings;
  bool get ok => errors.isEmpty;

  Validation merge(Validation o) =>
      Validation([...errors, ...o.errors], [...warnings, ...o.warnings]);
}

class MatchValidators {
  const MatchValidators._();

  // ---- numbering ----
  static int nextMatchNumber(Iterable<int> existing) =>
      existing.isEmpty ? 1 : existing.reduce((a, b) => a > b ? a : b) + 1;

  static String formatMatchNumber(int n) => n.toString().padLeft(3, '0');

  // ---- teams ----
  static List<MatchError> teams({
    String? homeId,
    String? awayId,
    required Set<String> approvedIds,
    bool allowPlaceholders = false,
  }) {
    final e = <MatchError>[];
    if (!allowPlaceholders && (homeId == null || awayId == null)) {
      e.add(MatchError.teamRequired);
    }
    if (homeId != null && awayId != null && homeId == awayId) {
      e.add(MatchError.sameTeam);
    }
    for (final id in [homeId, awayId]) {
      if (id != null && !approvedIds.contains(id)) {
        e.add(MatchError.teamNotApproved);
        break;
      }
    }
    return e;
  }

  // ---- schedule ----
  static int _min(TimeOfDay t) => t.hour * 60 + t.minute;

  static Validation schedule({
    DateTime? date,
    TimeOfDay? start,
    TimeOfDay? end,
    bool required = false,
    DateTime? tournamentStart,
    DateTime? tournamentEnd,
    bool tournamentClosed = false,
  }) {
    final e = <MatchError>[];
    final w = <MatchWarning>[];
    if (required && date == null) e.add(MatchError.invalidDate);
    if (required && start == null) e.add(MatchError.invalidTime);
    if (end != null && start == null) e.add(MatchError.invalidTime);
    if (end != null && start != null && _min(end) <= _min(start)) {
      e.add(MatchError.endBeforeStart);
    }
    if (date != null) {
      final d = DateTime(date.year, date.month, date.day);
      if (tournamentStart != null && d.isBefore(tournamentStart)) {
        w.add(MatchWarning.beforeTournamentStart);
      }
      if (tournamentEnd != null && d.isAfter(tournamentEnd)) {
        w.add(MatchWarning.afterTournamentEnd);
      }
    }
    if (tournamentClosed) w.add(MatchWarning.tournamentClosed);
    return Validation(e, w);
  }

  // ---- venue / map ----
  static bool isSafeHttpUrl(String s) {
    final u = Uri.tryParse(s.trim());
    return u != null &&
        (u.scheme == 'http' || u.scheme == 'https') &&
        u.host.isNotEmpty &&
        !s.contains(RegExp(r'\s'));
  }

  static List<MatchError> venue({double? latitude, double? longitude, String? mapUrl}) {
    final e = <MatchError>[];
    if ((latitude == null) != (longitude == null)) {
      e.add(MatchError.invalidCoordinates);
    } else if (latitude != null && longitude != null) {
      if (latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180 ||
          latitude.isNaN || longitude.isNaN) {
        e.add(MatchError.invalidCoordinates);
      }
    }
    final u = mapUrl?.trim();
    if (u != null && u.isNotEmpty && !isSafeHttpUrl(u)) e.add(MatchError.invalidMapUrl);
    return e;
  }

  // ---- status ----
  static List<MatchError> statusChange(MatchStatus from, MatchStatus to,
      {required bool hasResult}) {
    final e = <MatchError>[];
    if (!from.canMoveTo(to)) e.add(MatchError.statusTransition);
    if (to == MatchStatus.completed && !hasResult) e.add(MatchError.resultRequired);
    return e;
  }

  // ---- results ----
  static List<MatchError> _winnerRules(MatchResult r, String? homeId, String? awayId) {
    final e = <MatchError>[];
    if (r.isDraw) {
      if (r.winnerTeamId != null) e.add(MatchError.drawWithWinner);
    } else {
      if (r.winnerTeamId == null) {
        e.add(MatchError.missingWinner);
      } else if (r.winnerTeamId != homeId && r.winnerTeamId != awayId) {
        e.add(MatchError.winnerNotParticipant);
      }
    }
    return e;
  }

  static List<MatchError> footballResult(MatchResult r, {String? homeId, String? awayId}) {
    final e = <MatchError>[];
    if (r.homeScore < 0 || r.awayScore < 0) e.add(MatchError.invalidScore);
    e.addAll(_winnerRules(r, homeId, awayId));
    if (e.isEmpty) {
      if (r.isDraw && r.homeScore != r.awayScore) e.add(MatchError.winnerMismatch);
      if (!r.isDraw && r.homeScore != r.awayScore) {
        final expected = r.homeScore > r.awayScore ? homeId : awayId;
        if (r.winnerTeamId != expected) e.add(MatchError.winnerMismatch);
      }
      // Equal score with a winner is allowed (e.g. knockout decided on penalties).
    }
    return e;
  }

  static bool validOvers(double? o) {
    if (o == null) return true;
    if (o < 0 || o.isNaN) return false;
    return ((o * 10).round() % 10) <= 5;
  }

  static List<MatchError> cricketResult(MatchResult r, {String? homeId, String? awayId}) {
    final e = <MatchError>[];
    if (r.homeScore < 0 || r.awayScore < 0) e.add(MatchError.invalidScore);
    for (final w in [r.homeWickets, r.awayWickets]) {
      if (w != null && (w < 0 || w > 10)) {
        e.add(MatchError.invalidWickets);
        break;
      }
    }
    if (!validOvers(r.homeOvers) || !validOvers(r.awayOvers)) e.add(MatchError.invalidOvers);
    e.addAll(_winnerRules(r, homeId, awayId));
    return e;
  }

  static List<MatchError> result(MatchResult r, {String? homeId, String? awayId}) =>
      r.sport == MatchSport.cricket
          ? cricketResult(r, homeId: homeId, awayId: awayId)
          : footballResult(r, homeId: homeId, awayId: awayId);

  /// Suggested outcome for football from the scoreline.
  static ({String? winnerId, bool isDraw}) footballOutcome(
      int home, int away, String? homeId, String? awayId) {
    if (home == away) return (winnerId: null, isDraw: true);
    return (winnerId: home > away ? homeId : awayId, isDraw: false);
  }

  // ---- report ----
  static List<MatchError> report(String title, String summary, [String? notes]) {
    final t = title.trim();
    final s = summary.trim();
    final ok = t.isNotEmpty && t.length <= 120 && s.isNotEmpty && s.length <= 5000 &&
        (notes == null || notes.length <= 5000);
    return ok ? const [] : const [MatchError.invalidReport];
  }
}
