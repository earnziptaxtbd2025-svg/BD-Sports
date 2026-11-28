import 'dart:math';
import 'package:flutter/material.dart' show TimeOfDay;

enum MatchStatus {
  scheduled,
  ongoing,
  completed,
  cancelled;

  static MatchStatus fromDb(String? v) => MatchStatus.values
      .firstWhere((e) => e.name == v, orElse: () => MatchStatus.scheduled);

  /// Basic administrative transitions only (no walkover/postponement: Phase 1B).
  bool canMoveTo(MatchStatus next) {
    switch (this) {
      case MatchStatus.scheduled:
        return next != MatchStatus.scheduled;
      case MatchStatus.ongoing:
        return next == MatchStatus.completed || next == MatchStatus.cancelled;
      case MatchStatus.completed:
        return false;
      case MatchStatus.cancelled:
        return next == MatchStatus.scheduled;
    }
  }
}

enum MatchSport {
  football,
  cricket;

  static MatchSport fromDb(String? v) =>
      v == 'cricket' ? MatchSport.cricket : MatchSport.football;
}

enum SyncState {
  synced,
  pending,
  failed,
  conflict;

  static SyncState fromDb(String? v) => SyncState.values
      .firstWhere((e) => e.name == v, orElse: () => SyncState.synced);
}

String newMatchId() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String h(int i) => b[i].toRadixString(16).padLeft(2, '0');
  return '${h(0)}${h(1)}${h(2)}${h(3)}-${h(4)}${h(5)}-${h(6)}${h(7)}-'
      '${h(8)}${h(9)}-${h(10)}${h(11)}${h(12)}${h(13)}${h(14)}${h(15)}';
}

String? timeToDb(TimeOfDay? t) => t == null
    ? null
    : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';

TimeOfDay? timeFromDb(dynamic v) {
  if (v == null) return null;
  final p = v.toString().split(':');
  if (p.length < 2) return null;
  final h = int.tryParse(p[0]);
  final m = int.tryParse(p[1]);
  if (h == null || m == null) return null;
  return TimeOfDay(hour: h, minute: m);
}

String? dateToDb(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime? dateFromDb(dynamic v) {
  if (v == null) return null;
  final d = DateTime.tryParse(v.toString());
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

DateTime? tsFromDb(dynamic v) =>
    v == null ? null : DateTime.tryParse(v.toString());

String? tsToDb(DateTime? d) => d?.toUtc().toIso8601String();

Map<String, dynamic>? _one(dynamic v) {
  if (v is List) return v.isEmpty ? null : Map<String, dynamic>.from(v.first as Map);
  if (v is Map) return Map<String, dynamic>.from(v);
  return null;
}

String? _blankToNull(String? s) {
  final t = s?.trim();
  return (t == null || t.isEmpty) ? null : t;
}

class TournamentLite {
  const TournamentLite({
    required this.id,
    required this.name,
    required this.status,
    required this.sport,
    this.startDate,
    this.endDate,
  });
  final String id;
  final String name;
  final String status;
  final MatchSport sport;
  final DateTime? startDate;
  final DateTime? endDate;

  bool get isClosed => status == 'completed' || status == 'cancelled';

  factory TournamentLite.fromJson(Map<String, dynamic> j) => TournamentLite(
        id: j['id'] as String,
        name: (j['name'] ?? '') as String,
        status: (j['status'] ?? '') as String,
        sport: MatchSport.fromDb(j['sport'] as String?),
        startDate: dateFromDb(j['start_date']),
        endDate: dateFromDb(j['end_date']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'status': status,
        'sport': sport.name,
        'start_date': dateToDb(startDate),
        'end_date': dateToDb(endDate),
      };
}

class TeamLite {
  const TeamLite({required this.id, required this.name, this.logoUrl, this.location});
  final String id;
  final String name;
  final String? logoUrl;
  final String? location;

  factory TeamLite.fromJson(Map<String, dynamic> j) => TeamLite(
        id: j['id'] as String,
        name: (j['name'] ?? '') as String,
        logoUrl: j['logo_url'] as String?,
        location: j['location'] as String?,
      );

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'logo_url': logoUrl, 'location': location};
}

/// Basic final result for Football (goals) and Cricket (runs/wickets/overs).
/// For cricket, [isDraw] means tie / no result.
class MatchResult {
  const MatchResult({
    required this.matchId,
    required this.sport,
    required this.homeScore,
    required this.awayScore,
    this.homeWickets,
    this.awayWickets,
    this.homeOvers,
    this.awayOvers,
    this.winnerTeamId,
    this.isDraw = false,
    this.summary,
    this.updatedBy,
    this.updatedAt,
  });
  final String matchId;
  final MatchSport sport;
  final int homeScore;
  final int awayScore;
  final int? homeWickets;
  final int? awayWickets;
  final double? homeOvers;
  final double? awayOvers;
  final String? winnerTeamId;
  final bool isDraw;
  final String? summary;
  final String? updatedBy;
  final DateTime? updatedAt;

  factory MatchResult.fromJson(Map<String, dynamic> j) => MatchResult(
        matchId: j['match_id'] as String,
        sport: MatchSport.fromDb(j['sport'] as String?),
        homeScore: (j['home_score'] as num).toInt(),
        awayScore: (j['away_score'] as num).toInt(),
        homeWickets: (j['home_wickets'] as num?)?.toInt(),
        awayWickets: (j['away_wickets'] as num?)?.toInt(),
        homeOvers: (j['home_overs'] as num?)?.toDouble(),
        awayOvers: (j['away_overs'] as num?)?.toDouble(),
        winnerTeamId: j['winner_team_id'] as String?,
        isDraw: (j['is_draw'] ?? false) as bool,
        summary: j['summary'] as String?,
        updatedBy: j['updated_by'] as String?,
        updatedAt: tsFromDb(j['updated_at']),
      );

  Map<String, dynamic> toJson() => {
        'match_id': matchId,
        'sport': sport.name,
        'home_score': homeScore,
        'away_score': awayScore,
        'home_wickets': homeWickets,
        'away_wickets': awayWickets,
        'home_overs': homeOvers,
        'away_overs': awayOvers,
        'winner_team_id': winnerTeamId,
        'is_draw': isDraw,
        'summary': summary,
        'updated_by': updatedBy,
        'updated_at': tsToDb(updatedAt),
      };

  MatchResult stamped(String? userId, DateTime now) => MatchResult(
        matchId: matchId,
        sport: sport,
        homeScore: homeScore,
        awayScore: awayScore,
        homeWickets: homeWickets,
        awayWickets: awayWickets,
        homeOvers: homeOvers,
        awayOvers: awayOvers,
        winnerTeamId: winnerTeamId,
        isDraw: isDraw,
        summary: summary,
        updatedBy: userId,
        updatedAt: now,
      );
}

class MatchReport {
  const MatchReport({
    required this.matchId,
    required this.title,
    required this.summary,
    this.notes,
    this.isPublished = false,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
  });
  final String matchId;
  final String title;
  final String summary;
  final String? notes;
  final bool isPublished;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory MatchReport.fromJson(Map<String, dynamic> j) => MatchReport(
        matchId: j['match_id'] as String,
        title: (j['title'] ?? '') as String,
        summary: (j['summary'] ?? '') as String,
        notes: j['notes'] as String?,
        isPublished: (j['is_published'] ?? false) as bool,
        createdBy: j['created_by'] as String?,
        createdAt: tsFromDb(j['created_at']),
        updatedAt: tsFromDb(j['updated_at']),
      );

  Map<String, dynamic> toJson() => {
        'match_id': matchId,
        'title': title,
        'summary': summary,
        'notes': notes,
        'is_published': isPublished,
        'created_by': createdBy,
        'created_at': tsToDb(createdAt),
        'updated_at': tsToDb(updatedAt),
      };
}

class MatchHistoryEntry {
  const MatchHistoryEntry({
    required this.id,
    required this.matchId,
    required this.action,
    this.detail,
    this.actorId,
    required this.createdAt,
  });
  final String id;
  final String matchId;
  final String action;
  final String? detail;
  final String? actorId;
  final DateTime createdAt;

  bool get isLocal => id.startsWith('local-');

  factory MatchHistoryEntry.fromJson(Map<String, dynamic> j) => MatchHistoryEntry(
        id: j['id'] as String,
        matchId: j['match_id'] as String,
        action: (j['action'] ?? '') as String,
        detail: j['detail'] as String?,
        actorId: j['actor_id'] as String?,
        createdAt: tsFromDb(j['created_at']) ?? DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'match_id': matchId,
        'action': action,
        'detail': detail,
        'actor_id': actorId,
        'created_at': tsToDb(createdAt),
      };
}

/// Editable match information (everything an organizer may change in Step 1.9).
class MatchEdit {
  const MatchEdit({
    this.homeTeamId,
    this.awayTeamId,
    this.roundName,
    this.groupName,
    this.date,
    this.start,
    this.end,
    this.venueName,
    this.venueAddress,
    this.area,
    this.district,
    this.venueDescription,
    this.latitude,
    this.longitude,
    this.mapUrl,
    this.refereeName,
    this.refereeContact,
    this.refereeNote,
  });
  final String? homeTeamId;
  final String? awayTeamId;
  final String? roundName;
  final String? groupName;
  final DateTime? date;
  final TimeOfDay? start;
  final TimeOfDay? end;
  final String? venueName;
  final String? venueAddress;
  final String? area;
  final String? district;
  final String? venueDescription;
  final double? latitude;
  final double? longitude;
  final String? mapUrl;
  final String? refereeName;
  final String? refereeContact;
  final String? refereeNote;

  Map<String, dynamic> toPatch() => {
        'home_team_id': homeTeamId,
        'away_team_id': awayTeamId,
        'round_name': _blankToNull(roundName),
        'group_name': _blankToNull(groupName),
        'scheduled_date': dateToDb(date),
        'scheduled_start_time': timeToDb(start),
        'scheduled_end_time': timeToDb(end),
        'venue_name': _blankToNull(venueName),
        'venue_address': _blankToNull(venueAddress),
        'area': _blankToNull(area),
        'district': _blankToNull(district),
        'venue_description': _blankToNull(venueDescription),
        'latitude': latitude,
        'longitude': longitude,
        'map_url': _blankToNull(mapUrl),
        'referee_name': _blankToNull(refereeName),
        'referee_contact': _blankToNull(refereeContact),
        'referee_note': _blankToNull(refereeNote),
      };
}

class MatchEntity {
  const MatchEntity({
    required this.id,
    required this.tournamentId,
    required this.matchNumber,
    this.fixtureId,
    this.roundName,
    this.groupName,
    this.homeTeamId,
    this.awayTeamId,
    this.home,
    this.away,
    this.scheduledDate,
    this.startTime,
    this.endTime,
    this.venueName,
    this.venueAddress,
    this.area,
    this.district,
    this.venueDescription,
    this.latitude,
    this.longitude,
    this.mapUrl,
    this.refereeName,
    this.refereeContact,
    this.refereeNote,
    this.status = MatchStatus.scheduled,
    this.isManual = false,
    this.result,
    this.report,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
    this.completedAt,
    this.syncState = SyncState.synced,
  });

  final String id;
  final String tournamentId;
  final int matchNumber;
  final String? fixtureId;
  final String? roundName;
  final String? groupName;
  final String? homeTeamId;
  final String? awayTeamId;
  final TeamLite? home;
  final TeamLite? away;
  final DateTime? scheduledDate;
  final TimeOfDay? startTime;
  final TimeOfDay? endTime;
  final String? venueName;
  final String? venueAddress;
  final String? area;
  final String? district;
  final String? venueDescription;
  final double? latitude;
  final double? longitude;
  final String? mapUrl;
  final String? refereeName;
  final String? refereeContact; // private: only populated for managers
  final String? refereeNote; // private
  final MatchStatus status;
  final bool isManual;
  final MatchResult? result;
  final MatchReport? report;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? completedAt;
  final SyncState syncState;

  bool get isFixtureMatch => fixtureId != null || !isManual;
  bool get hasPlaceholderTeam => homeTeamId == null || awayTeamId == null;
  bool get hasMapData =>
      (latitude != null && longitude != null) || (mapUrl?.isNotEmpty ?? false);

  factory MatchEntity.fromJson(Map<String, dynamic> j) {
    final priv = _one(j['match_private_details']);
    final res = _one(j['match_results']);
    final rep = _one(j['match_reports']);
    final h = _one(j['home']);
    final a = _one(j['away']);
    return MatchEntity(
      id: j['id'] as String,
      tournamentId: j['tournament_id'] as String,
      matchNumber: (j['match_number'] as num).toInt(),
      fixtureId: j['fixture_id'] as String?,
      roundName: j['round_name'] as String?,
      groupName: j['group_name'] as String?,
      homeTeamId: j['home_team_id'] as String?,
      awayTeamId: j['away_team_id'] as String?,
      home: h == null ? null : TeamLite.fromJson(h),
      away: a == null ? null : TeamLite.fromJson(a),
      scheduledDate: dateFromDb(j['scheduled_date']),
      startTime: timeFromDb(j['scheduled_start_time']),
      endTime: timeFromDb(j['scheduled_end_time']),
      venueName: j['venue_name'] as String?,
      venueAddress: j['venue_address'] as String?,
      area: j['area'] as String?,
      district: j['district'] as String?,
      venueDescription: j['venue_description'] as String?,
      latitude: (j['latitude'] as num?)?.toDouble(),
      longitude: (j['longitude'] as num?)?.toDouble(),
      mapUrl: j['map_url'] as String?,
      refereeName: j['referee_name'] as String?,
      refereeContact: priv?['referee_contact'] as String?,
      refereeNote: priv?['referee_note'] as String?,
      status: MatchStatus.fromDb(j['match_status'] as String?),
      isManual: (j['is_manual'] ?? false) as bool,
      result: res == null ? null : MatchResult.fromJson(res),
      report: rep == null ? null : MatchReport.fromJson(rep),
      createdBy: j['created_by'] as String?,
      createdAt: tsFromDb(j['created_at']),
      updatedAt: tsFromDb(j['updated_at']),
      completedAt: tsFromDb(j['completed_at']),
      syncState: SyncState.fromDb(j['sync_state'] as String?),
    );
  }

  /// Same shape as the Supabase embedded select, plus local-only `sync_state`.
  Map<String, dynamic> toJson() => {
        'id': id,
        'tournament_id': tournamentId,
        'match_number': matchNumber,
        'fixture_id': fixtureId,
        'round_name': roundName,
        'group_name': groupName,
        'home_team_id': homeTeamId,
        'away_team_id': awayTeamId,
        'home': home?.toJson(),
        'away': away?.toJson(),
        'scheduled_date': dateToDb(scheduledDate),
        'scheduled_start_time': timeToDb(startTime),
        'scheduled_end_time': timeToDb(endTime),
        'venue_name': venueName,
        'venue_address': venueAddress,
        'area': area,
        'district': district,
        'venue_description': venueDescription,
        'latitude': latitude,
        'longitude': longitude,
        'map_url': mapUrl,
        'referee_name': refereeName,
        'match_private_details': {
          'referee_contact': refereeContact,
          'referee_note': refereeNote,
        },
        'match_status': status.name,
        'is_manual': isManual,
        'match_results': result?.toJson(),
        'match_reports': report?.toJson(),
        'created_by': createdBy,
        'created_at': tsToDb(createdAt),
        'updated_at': tsToDb(updatedAt),
        'completed_at': tsToDb(completedAt),
        'sync_state': syncState.name,
      };

  /// Row map used for creating the match on the server (RPC payload).
  Map<String, dynamic> toCreatePayload() {
    final j = toJson();
    return {
      for (final k in [
        'id', 'tournament_id', 'match_number', 'round_name', 'group_name',
        'home_team_id', 'away_team_id', 'scheduled_date', 'scheduled_start_time',
        'scheduled_end_time', 'venue_name', 'venue_address', 'area', 'district',
        'venue_description', 'latitude', 'longitude', 'map_url', 'referee_name',
      ])
        k: j[k],
      'referee_contact': refereeContact,
      'referee_note': refereeNote,
    };
  }

  /// The editable columns of this match, in the same key space as [MatchEdit.toPatch].
  Map<String, dynamic> editableMap() {
    final j = toJson();
    return {
      for (final k in [
        'home_team_id', 'away_team_id', 'round_name', 'group_name', 'scheduled_date',
        'scheduled_start_time', 'scheduled_end_time', 'venue_name', 'venue_address',
        'area', 'district', 'venue_description', 'latitude', 'longitude', 'map_url',
        'referee_name',
      ])
        k: j[k],
      'referee_contact': refereeContact,
      'referee_note': refereeNote,
    };
  }

  /// Only the keys of [patch] whose values differ from the current match.
  Map<String, dynamic> changedKeys(Map<String, dynamic> patch) {
    final cur = editableMap();
    return {
      for (final e in patch.entries)
        if (cur[e.key] != e.value) e.key: e.value,
    };
  }

  MatchEntity withPatch(
    Map<String, dynamic> patch, {
    TeamLite? home,
    TeamLite? away,
    SyncState? sync,
    DateTime? updatedAt,
  }) {
    final j = toJson();
    final priv = Map<String, dynamic>.from(j['match_private_details'] as Map);
    for (final e in patch.entries) {
      if (e.key == 'referee_contact' || e.key == 'referee_note') {
        priv[e.key] = e.value;
      } else {
        j[e.key] = e.value;
      }
    }
    j['match_private_details'] = priv;
    if (patch.containsKey('home_team_id')) j['home'] = home?.toJson();
    if (patch.containsKey('away_team_id')) j['away'] = away?.toJson();
    if (sync != null) j['sync_state'] = sync.name;
    if (updatedAt != null) j['updated_at'] = tsToDb(updatedAt);
    return MatchEntity.fromJson(j);
  }

  MatchEntity withState({
    MatchStatus? status,
    MatchResult? result,
    MatchReport? report,
    SyncState? sync,
    DateTime? completedAt,
    bool clearCompletedAt = false,
  }) {
    final j = toJson();
    if (status != null) j['match_status'] = status.name;
    if (result != null) j['match_results'] = result.toJson();
    if (report != null) j['match_reports'] = report.toJson();
    if (sync != null) j['sync_state'] = sync.name;
    if (clearCompletedAt) j['completed_at'] = null;
    if (completedAt != null) j['completed_at'] = tsToDb(completedAt);
    return MatchEntity.fromJson(j);
  }
}

enum MatchOpType { create, update, status, result, report }

enum MatchFailure { network, conflict, permission, validation }

/// One pending write; persisted by the app's existing outbox (see match_ports.dart).
class MatchOutboxOp {
  MatchOutboxOp({
    required this.id,
    required this.type,
    required this.matchId,
    required this.tournamentId,
    required this.payload,
    this.baseUpdatedAt,
    DateTime? createdAt,
    this.failure,
    this.failureCode,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id; // operation id = idempotency key
  final MatchOpType type;
  final String matchId;
  final String tournamentId;
  final Map<String, dynamic> payload;
  final String? baseUpdatedAt;
  final DateTime createdAt;
  MatchFailure? failure;
  String? failureCode;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'match_id': matchId,
        'tournament_id': tournamentId,
        'payload': payload,
        'base_updated_at': baseUpdatedAt,
        'created_at': tsToDb(createdAt),
        'failure': failure?.name,
        'failure_code': failureCode,
      };

  factory MatchOutboxOp.fromJson(Map<String, dynamic> j) => MatchOutboxOp(
        id: j['id'] as String,
        type: MatchOpType.values.firstWhere((e) => e.name == j['type']),
        matchId: j['match_id'] as String,
        tournamentId: j['tournament_id'] as String,
        payload: Map<String, dynamic>.from(j['payload'] as Map),
        baseUpdatedAt: j['base_updated_at'] as String?,
        createdAt: tsFromDb(j['created_at']),
        failure: j['failure'] == null
            ? null
            : MatchFailure.values.firstWhere((e) => e.name == j['failure']),
        failureCode: j['failure_code'] as String?,
      );
}
