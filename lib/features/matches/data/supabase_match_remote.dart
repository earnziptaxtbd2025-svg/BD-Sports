import 'dart:async';
import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../domain/match_models.dart';
import 'match_ports.dart';

const _teamCols = 'id,name,logo_url,location';
const _matchSelect = '*, home:teams!home_team_id($_teamCols), '
    'away:teams!away_team_id($_teamCols), match_results(*), match_reports(*), '
    'match_private_details(referee_contact,referee_note)';

class SupabaseMatchRemote implements MatchRemote {
  SupabaseMatchRemote(this._c);
  final SupabaseClient _c;

  static const _pageSize = 200;

  MatchRemoteException _map(Object e) {
    if (e is MatchRemoteException) return e;
    if (e is PostgrestException) {
      switch (e.code) {
        case '42501':
          return MatchRemoteException(MatchFailure.permission, e.code ?? '');
        case '23505':
          return MatchRemoteException(MatchFailure.conflict, '23505');
        case null:
          return MatchRemoteException(MatchFailure.network, 'no_code');
        default:
          return MatchRemoteException(
              MatchFailure.validation, e.message.isEmpty ? e.code! : e.message);
      }
    }
    if (e is SocketException || e is TimeoutException || e is HttpException) {
      return MatchRemoteException(MatchFailure.network, e.runtimeType.toString());
    }
    return MatchRemoteException(MatchFailure.network, e.runtimeType.toString());
  }

  Future<T> _guard<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (e) {
      throw _map(e);
    }
  }

  @override
  Future<TournamentLite> fetchTournament(String id) => _guard(() async {
        final r = await _c
            .from('tournaments')
            .select('id,name,status,sport,start_date,end_date')
            .eq('id', id)
            .single();
        return TournamentLite.fromJson(r);
      });

  @override
  Future<List<MatchEntity>> fetchMatches(String tournamentId) => _guard(() async {
        final out = <MatchEntity>[];
        var from = 0;
        while (true) {
          final rows = await _c
              .from('matches')
              .select(_matchSelect)
              .eq('tournament_id', tournamentId)
              .order('match_number')
              .range(from, from + _pageSize - 1);
          out.addAll(rows.map((r) => MatchEntity.fromJson(Map<String, dynamic>.from(r))));
          if (rows.length < _pageSize) break;
          from += _pageSize;
        }
        return out;
      });

  @override
  Future<MatchEntity?> fetchMatch(String id) => _guard(() async {
        final r = await _c.from('matches').select(_matchSelect).eq('id', id).maybeSingle();
        return r == null ? null : MatchEntity.fromJson(Map<String, dynamic>.from(r));
      });

  @override
  Future<List<TeamLite>> fetchApprovedTeams(String tournamentId) => _guard(() async {
        final rows = await _c
            .from('team_registrations')
            .select('team:teams($_teamCols)')
            .eq('tournament_id', tournamentId)
            .eq('status', 'approved');
        final teams = <TeamLite>[];
        for (final r in rows) {
          final t = r['team'];
          if (t is Map) teams.add(TeamLite.fromJson(Map<String, dynamic>.from(t)));
        }
        teams.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        return teams;
      });

  @override
  Future<List<MatchHistoryEntry>> fetchHistory(String matchId) => _guard(() async {
        final rows = await _c
            .from('match_history')
            .select()
            .eq('match_id', matchId)
            .order('created_at', ascending: false);
        return rows
            .map((r) => MatchHistoryEntry.fromJson(Map<String, dynamic>.from(r)))
            .toList();
      });

  @override
  Future<bool> canManage(String tournamentId) => _guard(() async {
        final r = await _c.rpc('match_can_manage', params: {'p_tournament': tournamentId});
        return r == true;
      });

  @override
  Future<String?> apply(MatchOutboxOp op, {String? baseUpdatedAt}) => _guard(() async {
        switch (op.type) {
          case MatchOpType.create:
            await _c.rpc('create_manual_match', params: {'p': op.payload});
            return await _updatedAt('matches', 'id', op.matchId);
          case MatchOpType.update:
          case MatchOpType.status:
            return _applyMatchUpdate(op, baseUpdatedAt);
          case MatchOpType.result:
            return _applyChild(op, 'match_results', baseUpdatedAt,
                {'updated_at', 'created_at'});
          case MatchOpType.report:
            return _applyChild(op, 'match_reports', baseUpdatedAt,
                {'updated_at', 'created_at'});
        }
      });

  Future<String?> _updatedAt(String table, String key, String id) async {
    final r = await _c.from(table).select('updated_at').eq(key, id).maybeSingle();
    return r?['updated_at'] as String?;
  }

  Future<String?> _applyMatchUpdate(MatchOutboxOp op, String? base) async {
    final payload = Map<String, dynamic>.from(op.payload);
    final priv = <String, dynamic>{
      if (payload.containsKey('referee_contact'))
        'referee_contact': payload.remove('referee_contact'),
      if (payload.containsKey('referee_note'))
        'referee_note': payload.remove('referee_note'),
    };
    String? updated;
    if (payload.isNotEmpty) {
      var q = _c.from('matches').update(payload).eq('id', op.matchId);
      if (base != null) q = q.eq('updated_at', base);
      final rows = await q.select('updated_at');
      if (rows.isEmpty) {
        final ok = await canManage(op.tournamentId);
        throw MatchRemoteException(
            ok ? MatchFailure.conflict : MatchFailure.permission, 'no_rows');
      }
      updated = rows.first['updated_at'] as String?;
    }
    if (priv.isNotEmpty) {
      await _c.from('match_private_details').upsert({'match_id': op.matchId, ...priv});
    }
    return updated;
  }

  /// Result / report rows: insert when new (duplicate => conflict), otherwise
  /// optimistic update guarded by the row's own updated_at.
  Future<String?> _applyChild(
      MatchOutboxOp op, String table, String? base, Set<String> drop) async {
    final payload = Map<String, dynamic>.from(op.payload)
      ..removeWhere((k, _) => drop.contains(k));
    if (base == null) {
      await _c.from(table).insert(payload);
      return null;
    }
    final values = Map<String, dynamic>.from(payload)..remove('match_id');
    final rows = await _c
        .from(table)
        .update(values)
        .eq('match_id', op.matchId)
        .eq('updated_at', base)
        .select('updated_at');
    if (rows.isEmpty) {
      final ok = await canManage(op.tournamentId);
      throw MatchRemoteException(
          ok ? MatchFailure.conflict : MatchFailure.permission, 'no_rows');
    }
    return null;
  }
}
