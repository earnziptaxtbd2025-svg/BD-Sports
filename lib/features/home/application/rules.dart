import '../domain/match_summary.dart';
import '../domain/sport.dart';
import '../domain/tournament.dart';
import 'bd_time.dart';

/// Pure, defensive client-side rules applied to whatever the repository
/// returns. The backend remains the real security boundary; these rules make
/// the UI safe against unexpected records and enforce the sorting contracts.
abstract final class TournamentRules {
  /// Drops hidden statuses, wrong sports, malformed records and duplicates.
  static List<Tournament> visible(Iterable<Tournament> source, {Sport? sport}) {
    final seen = <String>{};
    final out = <Tournament>[];
    for (final t in source) {
      if (!t.status.isHomeVisible) continue;
      if (sport != null && t.sport != sport) continue;
      if (t.id.isEmpty || t.name.trim().isEmpty) continue;
      if (!seen.add(t.id)) continue;
      out.add(t);
    }
    return out;
  }

  /// Only tournaments explicitly flagged as featured by the backend.
  static List<Tournament> featured(Iterable<Tournament> source, {Sport? sport}) {
    return visible(source, sport: sport).where((t) => t.isFeatured).toList();
  }

  /// Newest first by creation timestamp. Records without a timestamp cannot be
  /// called "new" and are excluded.
  static List<Tournament> newest(Iterable<Tournament> source, {Sport? sport}) {
    final list = visible(source, sport: sport)
        .where((t) => t.createdAt != null)
        .toList();
    list.sort((a, b) {
      final c = b.createdAt!.toUtc().compareTo(a.createdAt!.toUtc());
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    return list;
  }

  /// Status `upcoming`, starting on or after the beginning of today in
  /// Bangladesh, soonest first.
  static List<Tournament> upcoming(
    Iterable<Tournament> source, {
    required DateTime nowUtc,
    Sport? sport,
  }) {
    final todayStart = BdTime.startOfDayUtc(nowUtc);
    final list = visible(source, sport: sport).where((t) {
      final start = t.startDate;
      return t.status == TournamentStatus.upcoming &&
          start != null &&
          !start.toUtc().isBefore(todayStart);
    }).toList();
    list.sort((a, b) {
      final c = a.startDate!.toUtc().compareTo(b.startDate!.toUtc());
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    return list;
  }

  /// Soonest start first; records without a start date go last.
  static List<Tournament> soonestFirst(
    Iterable<Tournament> source, {
    Sport? sport,
  }) {
    final list = visible(source, sport: sport).toList();
    list.sort((a, b) {
      final aStart = a.startDate?.toUtc();
      final bStart = b.startDate?.toUtc();
      if (aStart == null && bStart == null) return a.id.compareTo(b.id);
      if (aStart == null) return 1;
      if (bStart == null) return -1;
      final c = aStart.compareTo(bStart);
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    return list;
  }

  /// Popular keeps the backend ranking (computed from a real signal) and only
  /// removes invalid / hidden records.
  static List<Tournament> popular(Iterable<Tournament> source, {Sport? sport}) {
    return visible(source, sport: sport);
  }
}

abstract final class MatchRules {
  /// Matches inside `[startUtc, endUtc)`, de-duplicated, soonest first.
  static List<MatchSummary> forRange(
    Iterable<MatchSummary> source, {
    required DateTime startUtc,
    required DateTime endUtc,
    Sport? sport,
  }) {
    final seen = <String>{};
    final out = <MatchSummary>[];
    for (final m in source) {
      final at = m.startsAt.toUtc();
      if (at.isBefore(startUtc) || !at.isBefore(endUtc)) continue;
      if (sport != null && m.sport != sport) continue;
      if (m.id.isEmpty || m.teamA.trim().isEmpty || m.teamB.trim().isEmpty) {
        continue;
      }
      if (!seen.add(m.id)) continue;
      out.add(m);
    }
    out.sort((a, b) {
      final c = a.startsAt.toUtc().compareTo(b.startsAt.toUtc());
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    return out;
  }
}
