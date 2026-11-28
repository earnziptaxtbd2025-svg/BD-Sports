/// Notification domain logic: preferences, event detection (outbox), fan-out, inbox ops, scheduling, push.
import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

import 'db.dart';
import 'timeutil.dart';

// ------------------------------------------------------------------ errors
class AppError implements Exception {
  final String message;
  AppError(this.message);
  int get status => 400;
  String get code => 'error';
  @override
  String toString() => '$runtimeType: $message';
}

class NotFound extends AppError {
  NotFound(super.message);
  @override
  int get status => 404;
  @override
  String get code => 'not_found';
}

class Forbidden extends AppError {
  Forbidden(super.message);
  @override
  int get status => 403;
  @override
  String get code => 'forbidden';
}

class ValidationError extends AppError {
  ValidationError(super.message);
  @override
  int get status => 422;
  @override
  String get code => 'validation_error';
}

// ------------------------------------------------------------------ constants
const Map<String, String> prefColumns = {
  'new_tournaments': 'new_tournament_enabled',
  'registration_started': 'registration_started_enabled',
  'registration_closed': 'registration_closed_enabled',
  'match_schedule_changes': 'match_schedule_changed_enabled',
  'tomorrow_matches': 'tomorrow_match_enabled',
};

/// event type -> preference key
const Map<String, String> eventPref = {
  'new_tournament': 'new_tournaments',
  'registration_started': 'registration_started',
  'registration_closed': 'registration_closed',
  'match_schedule_change': 'match_schedule_changes',
  'tomorrow_match': 'tomorrow_matches',
};

/// Notification Center tabs -> notification types
const Map<String, List<String>> groups = {
  'tournaments': ['new_tournament'],
  'registration': ['registration_started', 'registration_closed'],
  'matches': ['match_schedule_change', 'tomorrow_match'],
};

const List<String> publicStatuses = [
  'published', 'registration_open', 'registration_closed', 'ongoing', 'completed'
];

const Map<String, Set<String>> transitions = {
  'draft': {'pending_approval', 'published'},
  'pending_approval': {'draft', 'published'},
  'published': {'registration_open', 'registration_closed'},
  'registration_open': {'registration_closed'},
  'registration_closed': {'registration_open', 'ongoing'},
  'ongoing': {'completed'},
  'completed': <String>{},
};

const int maxEventAttempts = 5;
const int maxPushAttempts = 5;
const int reminderLocalHour = 18; // tomorrow-match reminders are generated from 18:00 tournament-local time
const int batchSizeDefault = 1000;

typedef Json = Map<String, Object?>;

// ------------------------------------------------------------------ preferences
Json getPreferences(Database conn, int userId) {
  final row = fetchOne(conn, 'SELECT * FROM notification_preferences WHERE user_id=?', [userId]);
  final prefs = <String, Object?>{
    for (final e in prefColumns.entries) e.key: row == null ? true : (row[e.value] as int) != 0, // default: ON
  };
  prefs['updated_at'] = row?['updated_at'];
  return prefs;
}

Json updatePreferences(Database conn, int userId, Object? data) {
  if (data is! Map || data.isEmpty) {
    throw ValidationError('Send at least one preference to update.');
  }
  final unknown = data.keys.where((k) => !prefColumns.containsKey(k)).map((k) => k.toString()).toList()
    ..sort();
  if (unknown.isNotEmpty) {
    throw ValidationError('Unknown preference: ${unknown.join(', ')}');
  }
  if (data.values.any((v) => v is! bool)) {
    throw ValidationError('Preference values must be true or false.');
  }
  tx(conn, () {
    conn.execute('INSERT OR IGNORE INTO notification_preferences(user_id, created_at, updated_at) VALUES(?,?,?)',
        [userId, iso(utcnow()), iso(utcnow())]);
    final keys = data.keys.toList();
    final sets = keys.map((k) => '${prefColumns[k]}=?').join(', '); // keys are whitelisted above
    conn.execute('UPDATE notification_preferences SET $sets, updated_at=? WHERE user_id=?',
        [for (final k in keys) (data[k] as bool) ? 1 : 0, iso(utcnow()), userId]);
  });
  return getPreferences(conn, userId);
}

// ------------------------------------------------------- event detection (outbox)

/// Record an event inside the caller's transaction. Returns false if it already exists.
bool emitEvent(Database conn, String etype, int ref, int version, [Json? payload]) {
  final src = (etype == 'match_schedule_change' || etype == 'tomorrow_match') ? 'match' : 'tournament';
  conn.execute(
      'INSERT OR IGNORE INTO notification_events(event_type,source_entity_type,event_reference_id,event_version,'
      'idempotency_key,payload,created_at) VALUES(?,?,?,?,?,?,?)',
      [etype, src, ref, version, '$etype:$ref:$version', jsonEncode(payload ?? {}), iso(utcnow())]);
  return conn.updatedRows == 1;
}

void _actorCanManage(Database conn, int actorId, int organizerId) {
  final u = fetchOne(conn, 'SELECT is_admin FROM users WHERE id=? AND is_active=1', [actorId]);
  if (u == null) {
    throw NotFound('User not found.');
  }
  if (actorId != organizerId && (u['is_admin'] as int) == 0) {
    throw Forbidden('Only the tournament organizer can do this.');
  }
}

Json changeTournamentStatus(Database conn, int tournamentId, Object? newStatus, int actorId) {
  if (newStatus is! String || !transitions.containsKey(newStatus)) {
    throw ValidationError('Invalid tournament status.');
  }
  return tx<Json>(conn, () {
    final t = fetchOne(conn, 'SELECT * FROM tournaments WHERE id=?', [tournamentId]);
    if (t == null) {
      throw NotFound('Tournament not found.');
    }
    _actorCanManage(conn, actorId, t['organizer_id'] as int);
    final old = t['status'] as String;
    if (old == newStatus) {
      return {'changed': false, 'status': old};
    }
    if (!transitions[old]!.contains(newStatus)) {
      throw ValidationError('Cannot change status from $old to $newStatus.');
    }
    conn.execute('UPDATE tournaments SET status=? WHERE id=?', [newStatus, tournamentId]);
    var recorded = 0;
    final at = <String, Object?>{'at': iso(utcnow())};
    final publishedAt = t['published_at'];
    if (publicStatuses.contains(newStatus) && (publishedAt == null || publishedAt == '')) {
      conn.execute('UPDATE tournaments SET published_at=? WHERE id=?', [at['at'], tournamentId]);
      if (emitEvent(conn, 'new_tournament', tournamentId, 1, at)) recorded++;
    }
    if (newStatus == 'registration_open') {
      final seq = (t['reg_open_seq'] as int) + 1;
      conn.execute('UPDATE tournaments SET reg_open_seq=? WHERE id=?', [seq, tournamentId]);
      if (emitEvent(conn, 'registration_started', tournamentId, seq, at)) recorded++;
    }
    if (newStatus == 'registration_closed') {
      final seq = (t['reg_close_seq'] as int) + 1;
      conn.execute('UPDATE tournaments SET reg_close_seq=? WHERE id=?', [seq, tournamentId]);
      if (emitEvent(conn, 'registration_closed', tournamentId, seq, at)) recorded++;
    }
    return {'changed': true, 'status': newStatus, 'events_recorded': recorded};
  });
}

Json setMatchSchedule(Database conn, int matchId, Object? scheduledAt, int actorId) {
  final String newS;
  try {
    newS = iso(parseUtc(scheduledAt is String ? scheduledAt : 'None'));
  } on FormatException {
    throw ValidationError('scheduled_at must be an ISO-8601 timestamp with a UTC offset.');
  }
  return tx<Json>(conn, () {
    final m = fetchOne(
        conn,
        'SELECT m.*, t.organizer_id FROM matches m JOIN tournaments t ON t.id=m.tournament_id WHERE m.id=?',
        [matchId]);
    if (m == null) {
      throw NotFound('Match not found.');
    }
    _actorCanManage(conn, actorId, m['organizer_id'] as int);
    if (m['status'] == 'cancelled' || m['status'] == 'completed') {
      throw ValidationError('A cancelled or completed match cannot be rescheduled.');
    }
    final oldS = m['scheduled_at'] as String?;
    if (oldS == newS) {
      return {'changed': false, 'scheduled_at': oldS};
    }
    final version = (m['schedule_version'] as int) + 1;
    conn.execute("UPDATE matches SET scheduled_at=?, schedule_version=?, status='scheduled' WHERE id=?",
        [newS, version, matchId]);
    if (oldS != null && oldS.isNotEmpty) {
      // first-time scheduling is not a "change"
      emitEvent(conn, 'match_schedule_change', matchId, version, {'old': oldS, 'new': newS});
    }
    return {'changed': true, 'scheduled_at': newS, 'previous': oldS};
  });
}

void setMatchStatus(Database conn, int matchId, Object? status, int actorId) {
  const valid = ['scheduled', 'postponed', 'cancelled', 'completed', 'live'];
  if (status is! String || !valid.contains(status)) {
    throw ValidationError('Invalid match status.');
  }
  tx<void>(conn, () {
    final m = fetchOne(conn,
        'SELECT m.id, t.organizer_id FROM matches m JOIN tournaments t ON t.id=m.tournament_id WHERE m.id=?',
        [matchId]);
    if (m == null) {
      throw NotFound('Match not found.');
    }
    _actorCanManage(conn, actorId, m['organizer_id'] as int);
    conn.execute('UPDATE matches SET status=? WHERE id=?', [status, matchId]);
  });
}

/// Record tomorrow-match events. Safe to run repeatedly (unique event key per match + local date).
int runTomorrowJob(Database conn, [DateTime? now, int minLocalHour = reminderLocalHour]) {
  final n = (now ?? utcnow()).toUtc();
  final rows = fetchAll(
      conn,
      'SELECT m.id, m.scheduled_at, t.timezone FROM matches m JOIN tournaments t ON t.id=m.tournament_id'
      " WHERE m.status='scheduled' AND m.scheduled_at>=? AND m.scheduled_at<? AND t.status IN"
      " ('published','registration_open','registration_closed','ongoing')"
      ' AND m.home_team_id IS NOT NULL AND m.away_team_id IS NOT NULL',
      [iso(n), iso(n.add(const Duration(hours: 72)))]);
  var created = 0;
  tx<void>(conn, () {
    for (final r in rows) {
      final int mdateKey;
      final int tomorrowKey;
      final int localHour;
      try {
        final tzName = r['timezone'] as String?;
        final localNow = localTime(n, tzName);
        mdateKey = dateKey(localTime(parseUtc(r['scheduled_at'] as String), tzName));
        tomorrowKey = dateKey(DateTime.utc(localNow.year, localNow.month, localNow.day).add(const Duration(days: 1)));
        localHour = localNow.hour;
      } on FormatException {
        continue; // invalid scheduled date -> never remind
      }
      if (localHour < minLocalHour || mdateKey != tomorrowKey) {
        continue;
      }
      if (emitEvent(conn, 'tomorrow_match', r['id'] as int, mdateKey)) created++;
    }
  });
  return created;
}

// ------------------------------------------------------------------ fan-out
String _cap(String? s) {
  final t = (s ?? '').trim();
  if (t.isEmpty) return '';
  return t[0].toUpperCase() + t.substring(1).toLowerCase();
}

String _day(String utcS, String? tzName) => fmtLocal(utcS, tzName).split(', ')[0];

/// Stage: event -> preference category key (throws on an unknown/invalid event type).
String identifyCategory(Map<String, Object?> ev) {
  final key = eventPref[ev['event_type']];
  if (key == null) {
    throw ValidationError('Invalid notification category.');
  }
  return key;
}

/// Rendered notification content + the SQL describing its audience.
class Built {
  final Json content;
  final String audSql;
  final List<Object?> audParams;
  Built(this.content, this.audSql, this.audParams);
}

/// Stage: validate event against live data and render content. Returns null when nothing should be sent.
Built? buildNotification(Database conn, Map<String, Object?> ev) {
  final et = ev['event_type'] as String;
  final ref = ev['event_reference_id'] as int;
  final rawPayload = ev['payload'] as String?;
  final payload = Map<String, Object?>.from(
      jsonDecode(rawPayload == null || rawPayload.isEmpty ? '{}' : rawPayload) as Map);

  if (et == 'new_tournament' || et == 'registration_started' || et == 'registration_closed') {
    final t = fetchOne(conn, 'SELECT * FROM tournaments WHERE id=?', [ref]);
    if (t == null || t['status'] == 'draft' || t['status'] == 'pending_approval') {
      return null; // never public -> never notify
    }
    final tzName = t['timezone'] as String?;
    final name = t['name'] as String;
    final sport = t['sport'] as String;
    final location = t['location'] as String?;
    final startDate = t['start_date'] as String?;
    final deadline = t['registration_deadline'] as String?;
    final atRaw = payload['at'];
    final at = (atRaw is String && atRaw.isNotEmpty) ? atRaw : ev['created_at'] as String;
    final areaSql = '(? IS NULL OR u.area IS NULL OR u.area=?) AND u.id<>?';
    final areaParams = <Object?>[t['area'], t['area'], t['organizer_id']];

    final String title;
    final List<String> lines;
    final String aType, aTarget;
    final String audSql;
    final List<Object?> audParams;
    if (et == 'new_tournament') {
      title = 'New Tournament Published!';
      lines = [
        'A new ${sport.toLowerCase()} tournament is now available.',
        'Tournament: $name',
        'Sport: ${_cap(sport)}',
      ];
      if (location != null && location.isNotEmpty) lines.add('Location: $location');
      if (startDate != null && startDate.isNotEmpty) lines.add('Starts: ${fmtDate(startDate)}');
      if (t['status'] == 'registration_open') lines.add('Registration: Open now');
      if (deadline != null && deadline.isNotEmpty) {
        lines.add('Registration deadline: ${fmtLocal(deadline, tzName)}');
      }
      lines.add('Published: ${_day(at, tzName)}');
      aType = 'view_tournament';
      aTarget = '/tournaments/$ref';
      audSql = areaSql;
      audParams = areaParams;
    } else if (et == 'registration_started') {
      title = 'Tournament Registration Started!';
      lines = ['Registration is now open for $name.', 'Sport: ${_cap(sport)}'];
      if (location != null && location.isNotEmpty) lines.add('Location: $location');
      lines.add('Registration started: ${_day(at, tzName)}');
      if (deadline != null && deadline.isNotEmpty) lines.add('Deadline: ${fmtLocal(deadline, tzName)}');
      aType = 'register';
      aTarget = '/tournaments/$ref/register';
      audSql = areaSql;
      audParams = areaParams;
    } else {
      title = 'Registration Closed!';
      lines = ['Registration for $name is now closed.', 'Closed on: ${_day(at, tzName)}'];
      aType = 'view_tournament';
      aTarget = '/tournaments/$ref';
      audSql = 'u.id IN (SELECT tm.user_id FROM team_members tm JOIN tournament_teams tt ON tt.team_id=tm.team_id'
          ' WHERE tt.tournament_id=? UNION SELECT te.captain_id FROM teams te JOIN tournament_teams tt'
          ' ON tt.team_id=te.id WHERE tt.tournament_id=? AND te.captain_id IS NOT NULL)';
      audParams = [ref, ref];
    }
    final content = <String, Object?>{
      'title': title,
      'message': lines.join('\n'),
      'tournament_id': ref,
      'match_id': null,
      'action_type': aType,
      'action_target': aTarget,
      'image_url': t['logo_url'],
      'payload': {
        'tournament_name': name,
        'sport': sport,
        'location': location,
        'start_date': startDate,
        'registration_deadline': deadline,
        'event_at': at,
      },
    };
    return Built(content, audSql, audParams);
  }

  final m = fetchOne(
      conn,
      'SELECT m.*, t.name AS tname, t.timezone AS tz, t.status AS tstatus,'
      ' h.name AS hname, a.name AS aname, t.logo_url AS logo FROM matches m'
      ' JOIN tournaments t ON t.id=m.tournament_id'
      ' JOIN teams h ON h.id=m.home_team_id JOIN teams a ON a.id=m.away_team_id'
      ' WHERE m.id=?',
      [ref]);
  if (m == null) {
    return null;
  }
  const audSql = 'u.id IN (SELECT user_id FROM team_members WHERE team_id IN (?,?) UNION SELECT captain_id FROM teams'
      ' WHERE id IN (?,?) AND captain_id IS NOT NULL)';
  final h = m['home_team_id'], a = m['away_team_id'];
  final audParams = <Object?>[h, a, h, a];
  final hname = m['hname'] as String, aname = m['aname'] as String, tname = m['tname'] as String;
  final tzName = m['tz'] as String?;
  final venue = m['venue'] as String?;
  final matchNumber = m['match_number'];
  final base = <String, Object?>{
    'home': hname,
    'away': aname,
    'tournament_name': tname,
    'venue': venue,
    'match_number': matchNumber,
  };
  final List<String> lines;
  final String title;
  final Map<String, Object?> extra;
  if (et == 'match_schedule_change') {
    if (m['status'] == 'cancelled' || m['status'] == 'completed') {
      return null;
    }
    final old = payload['old'] as String;
    final nw = payload['new'] as String;
    lines = ['The match between $hname and $aname has been rescheduled.', 'Tournament: $tname'];
    if (matchNumber != null && matchNumber != 0) lines.add('Match: #$matchNumber');
    lines
      ..add('Previous Schedule: ${fmtLocal(old, tzName)}')
      ..add('Updated Schedule: ${fmtLocal(nw, tzName)}');
    title = 'Match Schedule Updated!';
    extra = {'previous': old, 'new': nw};
  } else {
    // tomorrow_match: re-validate against current data
    final sched = m['scheduled_at'] as String?;
    if (m['status'] != 'scheduled' || sched == null || sched.isEmpty ||
        m['tstatus'] == 'draft' || m['tstatus'] == 'pending_approval') {
      return null;
    }
    if (dateKey(localTime(parseUtc(sched), tzName)) != ev['event_version']) {
      return null; // match was moved to another day after this event was recorded
    }
    final when = fmtLocal(sched, tzName);
    lines = [
      '$hname will play against $aname tomorrow at ${when.split(', ')[1]}.',
      'Tournament: $tname',
    ];
    if (matchNumber != null && matchNumber != 0) lines.add('Match: #$matchNumber');
    lines.add('Date: ${when.split(', ')[0]}');
    title = 'Your Match Is Tomorrow!';
    extra = {'scheduled_at': sched};
  }
  if (venue != null && venue.isNotEmpty) lines.add('Venue: $venue');
  final content = <String, Object?>{
    'title': title,
    'message': lines.join('\n'),
    'tournament_id': m['tournament_id'],
    'match_id': ref,
    'action_type': 'view_match',
    'action_target': '/matches/$ref',
    'image_url': m['logo'],
    'payload': {...base, ...extra},
  };
  return Built(content, audSql, audParams);
}

/// Stage: recipient identification + preference validation. Keyset-paginated (ids > [after]).
List<int> resolveRecipients(Database conn, Map<String, Object?> ev,
    {int after = 0, int limit = batchSizeDefault, Built? built}) {
  final b = built ?? buildNotification(conn, ev);
  if (b == null) {
    return [];
  }
  final col = prefColumns[identifyCategory(ev)]; // whitelisted column name
  final sql = 'SELECT u.id FROM users u LEFT JOIN notification_preferences p ON p.user_id=u.id'
      ' WHERE u.is_active=1 AND COALESCE(p.$col,1)=1 AND u.id>? AND ${b.audSql} ORDER BY u.id LIMIT ?';
  return [
    for (final r in conn.select(sql, [after, ...b.audParams, limit])) r.values.first as int,
  ];
}

/// Fan an event out to its recipients in short per-batch transactions. Idempotent (UNIQUE(user,event)).
int fanoutEvent(Database conn, Map<String, Object?> ev,
    {bool pushEnabled = false, int batchSize = batchSizeDefault}) {
  final built = buildNotification(conn, ev);
  if (built == null) {
    return 0;
  }
  final content = built.content;
  var total = 0;
  var last = 0;
  while (true) {
    final ids = resolveRecipients(conn, ev, after: last, limit: batchSize, built: built);
    if (ids.isEmpty) {
      break;
    }
    final now = iso(utcnow());
    final payloadJson = jsonEncode(content['payload']);
    total += tx<int>(conn, () {
      // one short transaction per batch: never blocks other writers for long
      final stmt = conn.prepare(
          'INSERT OR IGNORE INTO user_notifications(user_id,event_id,notification_type,title,message,'
          'tournament_id,match_id,action_type,action_target,image_url,payload,created_at)'
          ' VALUES(?,?,?,?,?,?,?,?,?,?,?,?)');
      var inserted = 0;
      try {
        for (final uid in ids) {
          stmt.execute([
            uid, ev['id'], ev['event_type'], content['title'], content['message'], content['tournament_id'],
            content['match_id'], content['action_type'], content['action_target'], content['image_url'],
            payloadJson, now,
          ]);
          inserted += conn.updatedRows;
        }
      } finally {
        stmt.dispose();
      }
      if (pushEnabled) {
        conn.execute(
            'INSERT OR IGNORE INTO push_deliveries(notification_id,device_token_id,next_attempt_at,updated_at)'
            ' SELECT n.id, d.id, ?, ? FROM user_notifications n JOIN device_tokens d'
            ' ON d.user_id=n.user_id AND d.is_active=1 WHERE n.event_id=? AND n.user_id BETWEEN ? AND ?',
            [now, now, ev['id'], ids.first, ids.last]);
      }
      return inserted;
    });
    last = ids.last;
    if (ids.length < batchSize) {
      break;
    }
  }
  return total;
}

/// Worker step: claim events, fan out to recipients, mark done. Idempotent and retry-safe.
int processPendingEvents(Database conn,
    {int limit = 100, bool pushEnabled = false, int batchSize = batchSizeDefault, DateTime? now}) {
  final n = (now ?? utcnow()).toUtc();
  final stale = iso(n.subtract(const Duration(minutes: 5)));
  final rows = fetchAll(
      conn,
      "SELECT * FROM notification_events WHERE (processing_status IN ('pending','failed')"
      " OR (processing_status='processing' AND claimed_at<?)) AND attempts<? ORDER BY id LIMIT ?",
      [stale, maxEventAttempts, limit]);
  var done = 0;
  for (final row in rows) {
    final ev = Map<String, Object?>.from(row);
    final claimed = tx<int>(conn, () {
      conn.execute(
          "UPDATE notification_events SET processing_status='processing', attempts=attempts+1, claimed_at=?"
          " WHERE id=? AND (processing_status IN ('pending','failed') OR (processing_status='processing'"
          ' AND claimed_at<?))',
          [iso(n), ev['id'], stale]);
      return conn.updatedRows;
    });
    if (claimed == 0) {
      continue; // another worker has it
    }
    try {
      fanoutEvent(conn, ev, pushEnabled: pushEnabled, batchSize: batchSize);
      conn.execute(
          "UPDATE notification_events SET processing_status='done', processed_at=?, last_error=NULL WHERE id=?",
          [iso(utcnow()), ev['id']]);
      done++;
    } catch (exc) {
      // recorded, retried on next run
      final attempts = (ev['attempts'] as int) + 1;
      final msg = exc.toString();
      conn.execute('UPDATE notification_events SET processing_status=?, last_error=? WHERE id=?',
          [attempts >= maxEventAttempts ? 'dead' : 'failed', msg.length > 300 ? msg.substring(0, 300) : msg, ev['id']]);
    }
  }
  return done;
}

// ------------------------------------------------------------------ inbox
Json _serialize(Row r) {
  const keys = [
    'id', 'notification_type', 'title', 'message', 'tournament_id', 'match_id', 'action_type',
    'action_target', 'image_url', 'created_at', 'read_at'
  ];
  final d = <String, Object?>{for (final k in keys) k: r[k]};
  d['is_read'] = (r['is_read'] as int) != 0;
  d['payload'] = jsonDecode(r['payload'] as String);
  return d;
}

/// [limit] and [beforeId] may be ints or numeric strings (query-string values).
Json listNotifications(Database conn, int userId,
    {Object? limit = 20, Object? beforeId, bool unreadOnly = false, String? ntype, String? group}) {
  final int lim;
  final parsed = limit is int ? limit : int.tryParse(limit?.toString() ?? '');
  if (parsed == null) {
    throw ValidationError('Invalid limit.');
  }
  lim = parsed < 1 ? 1 : (parsed > 50 ? 50 : parsed);
  var sql = 'SELECT * FROM user_notifications WHERE user_id=?';
  final args = <Object?>[userId];
  if (group != null && group.isNotEmpty) {
    final types = groups[group];
    if (types == null) {
      throw ValidationError('Invalid notification group.');
    }
    sql += ' AND notification_type IN (${List.filled(types.length, '?').join(',')})';
    args.addAll(types);
  }
  if (ntype != null && ntype.isNotEmpty) {
    if (!eventPref.containsKey(ntype)) {
      throw ValidationError('Invalid notification category.');
    }
    sql += ' AND notification_type=?';
    args.add(ntype);
  }
  if (unreadOnly) {
    sql += ' AND is_read=0';
  }
  if (beforeId != null) {
    final bid = beforeId is int ? beforeId : int.tryParse(beforeId.toString());
    if (bid == null) {
      throw ValidationError('Invalid cursor.');
    }
    sql += ' AND id<?';
    args.add(bid);
  }
  final rows = fetchAll(conn, '$sql ORDER BY id DESC LIMIT ?', [...args, lim + 1]);
  final items = rows.take(lim).map(_serialize).toList();
  return {
    'items': items,
    'next_cursor': rows.length > lim ? items.last['id'] : null,
    'unread_count': unreadCount(conn, userId),
  };
}

int unreadCount(Database conn, int userId) =>
    scalarInt(conn, 'SELECT COUNT(*) FROM user_notifications WHERE user_id=? AND is_read=0', [userId]);

Json _setRead(Database conn, int userId, int nid, bool read) {
  final changed = tx<int>(conn, () {
    conn.execute('UPDATE user_notifications SET is_read=?, read_at=? WHERE id=? AND user_id=?',
        [read ? 1 : 0, read ? iso(utcnow()) : null, nid, userId]);
    return conn.updatedRows;
  });
  if (changed == 0) {
    // not found OR belongs to someone else: indistinguishable on purpose
    throw NotFound('Notification not found.');
  }
  return {'id': nid, 'is_read': read, 'unread_count': unreadCount(conn, userId)};
}

Json markRead(Database conn, int userId, int nid) => _setRead(conn, userId, nid, true);

Json markUnread(Database conn, int userId, int nid) => _setRead(conn, userId, nid, false);

Json markAllRead(Database conn, int userId) {
  final updated = tx<int>(conn, () {
    conn.execute('UPDATE user_notifications SET is_read=1, read_at=? WHERE user_id=? AND is_read=0',
        [iso(utcnow()), userId]);
    return conn.updatedRows;
  });
  return {'updated': updated, 'unread_count': 0};
}

Json deleteNotification(Database conn, int userId, int nid) {
  final deleted = tx<int>(conn, () {
    conn.execute('DELETE FROM user_notifications WHERE id=? AND user_id=?', [nid, userId]);
    return conn.updatedRows;
  });
  if (deleted == 0) {
    throw NotFound('Notification not found.');
  }
  return {'deleted': nid, 'unread_count': unreadCount(conn, userId)};
}

// ------------------------------------------------------------------ devices & push
final RegExp tokenRe = RegExp(r'^[A-Za-z0-9_\-:.]{10,4096}$');
const int maxDevices = 10;

Json registerDevice(Database conn, int userId, Object? token, Object? platform) {
  if (token is! String || !tokenRe.hasMatch(token)) {
    throw ValidationError('Invalid device token.');
  }
  if (platform != 'android' && platform != 'ios' && platform != 'web') {
    throw ValidationError('platform must be android, ios or web.');
  }
  final now = iso(utcnow());
  tx<void>(conn, () {
    final existing = fetchOne(conn, 'SELECT id, user_id FROM device_tokens WHERE device_token=?', [token]);
    if (existing != null) {
      // same physical device re-registered (possibly after another login): re-assign
      conn.execute('UPDATE device_tokens SET user_id=?, platform=?, is_active=1, last_used_at=? WHERE id=?',
          [userId, platform, now, existing['id']]);
    } else {
      final n = scalarInt(conn, 'SELECT COUNT(*) FROM device_tokens WHERE user_id=? AND is_active=1', [userId]);
      if (n >= maxDevices) {
        throw ValidationError('Too many registered devices.');
      }
      conn.execute(
          'INSERT INTO device_tokens(user_id,device_token,platform,last_used_at,created_at) VALUES(?,?,?,?,?)',
          [userId, token, platform, now, now]);
    }
  });
  return {'registered': true};
}

Json unregisterDevice(Database conn, int userId, String token) {
  tx<void>(conn, () {
    conn.execute('UPDATE device_tokens SET is_active=0 WHERE device_token=? AND user_id=?', [token, userId]);
  });
  return {'unregistered': true};
}

/// Provider says the device token is permanently invalid.
class InvalidToken implements Exception {}

/// Provider/network temporarily failing - retry later.
class ProviderUnavailable implements Exception {}

/// Adapter interface. Implement [send] for FCM/APNs; see README. No provider ships configured.
class PushProvider {
  bool get configured => false;
  Future<void> send(String token, Map<String, Object?> payload) async => throw UnimplementedError();
}

/// Deliver queued pushes with exponential backoff. In-app notifications are never touched.
Future<Map<String, int>> dispatchPush(Database conn, PushProvider? provider,
    {int limit = 200, DateTime? now}) async {
  final out = <String, int>{'sent': 0, 'failed': 0, 'invalid': 0};
  if (provider == null || !provider.configured) {
    return out;
  }
  final n = (now ?? utcnow()).toUtc();
  final rows = fetchAll(
      conn,
      'SELECT p.id, p.attempts, d.id AS did, d.device_token, n.id AS nid, n.title, n.message, n.action_type,'
      ' n.action_target FROM push_deliveries p JOIN device_tokens d ON d.id=p.device_token_id'
      " JOIN user_notifications n ON n.id=p.notification_id WHERE p.status IN ('pending','failed')"
      ' AND p.attempts<? AND p.next_attempt_at<=? ORDER BY p.id LIMIT ?',
      [maxPushAttempts, iso(n), limit]);
  for (final r in rows) {
    final payload = <String, Object?>{
      'notification_id': r['nid'],
      'title': r['title'],
      'body': (r['message'] as String).split('\n').first,
      'action_type': r['action_type'],
      'action_target': r['action_target'],
    };
    var status = 'sent';
    String? err;
    var delay = 0;
    try {
      await provider.send(r['device_token'] as String, payload);
    } on InvalidToken {
      status = 'invalid';
      conn.execute('UPDATE device_tokens SET is_active=0 WHERE id=?', [r['did']]);
    } catch (exc) {
      // ProviderUnavailable, network errors...
      status = 'failed';
      err = exc.runtimeType.toString();
      delay = 60 * (1 << (r['attempts'] as int));
    }
    conn.execute(
        'UPDATE push_deliveries SET status=?, attempts=attempts+1, last_error=?, next_attempt_at=?, updated_at=?'
        ' WHERE id=?',
        [status, err, iso(n.add(Duration(seconds: delay))), iso(n), r['id']]);
    out[status] = out[status]! + 1;
  }
  return out;
}
