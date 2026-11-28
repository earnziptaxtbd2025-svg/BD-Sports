import '../models/admin_exceptions.dart';
import '../models/admin_models.dart';
import 'admin_repository.dart';

T? _find<T>(Iterable<T> it, bool Function(T) test) {
  for (final e in it) {
    if (test(e)) return e;
  }
  return null;
}

bool _has(String q, Iterable<String?> fields) {
  if (q.trim().isEmpty) return true;
  final n = q.trim().toLowerCase();
  for (final f in fields) {
    if (f != null && f.toLowerCase().contains(n)) return true;
  }
  return false;
}

/// Reference implementation that enforces ALL admin rules (authorisation,
/// status transitions, duplicate/concurrent protection, self-block, audit log)
/// in the data layer. Swap it for an HTTP/Supabase implementation of
/// [AdminRepository] when the backend exists; the UI does not change.
class InMemoryAdminRepository implements AdminRepository {
  InMemoryAdminRepository({
    required List<AdminUser> users,
    required List<Organizer> organizers,
    required List<Tournament> tournaments,
    required List<Report> reports,
    List<AdminActionLog>? logs,
    this.latency = Duration.zero,
    this.demo = true,
    DateTime Function()? clock,
  })  : _users = List.of(users),
        _organizers = List.of(organizers),
        _tournaments = List.of(tournaments),
        _reports = List.of(reports),
        _logs = List.of(logs ?? const []),
        _clock = clock ?? DateTime.now;

  final List<AdminUser> _users;
  final List<Organizer> _organizers;
  final List<Tournament> _tournaments;
  final List<Report> _reports;
  final List<AdminActionLog> _logs;
  final Duration latency;
  final bool demo;
  final DateTime Function() _clock;
  int _logSeq = 1;

  @override
  bool get isDemo => demo;

  // ---- test / inspection helpers ------------------------------------------
  List<Tournament> get allTournaments => List.unmodifiable(_tournaments);
  List<AdminUser> get allUsers => List.unmodifiable(_users);

  // ---- security core ---------------------------------------------------------
  AdminUser _authorize(AdminSession? s) {
    if (s == null) throw const UnauthorizedException();
    final u = _find(_users, (e) => e.id == s.userId);
    // Re-verified against stored data, never trusting the session alone.
    if (u == null || u.role != AppRole.admin || u.status == AccountStatus.blocked) {
      throw const ForbiddenException();
    }
    if (s.role != AppRole.admin || s.isBlocked) throw const ForbiddenException();
    return u;
  }

  Future<T> _run<T>(AdminSession? s, T Function(AdminUser admin) body) async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    final admin = _authorize(s);
    return body(admin);
  }

  PageResult<T> _page<T>(List<T> all, int page, int size) {
    final p = page < 1 ? 1 : page;
    final start = (p - 1) * size;
    final items = start >= all.length ? <T>[] : all.sublist(start, (start + size).clamp(0, all.length).toInt());
    return PageResult(items: items, total: all.length, page: p, pageSize: size);
  }

  bool _isRecent(DateTime d) => _clock().difference(d).inDays < 7;

  void _log(AdminUser admin, AdminActionType type, String targetType, String targetId, String targetName,
      String prev, String next, String? reason) {
    _logs.add(AdminActionLog(
      id: 'log-${_logSeq++}',
      adminId: admin.id,
      adminName: admin.name,
      actionType: type,
      targetType: targetType,
      targetId: targetId,
      targetName: targetName,
      previousStatus: prev,
      newStatus: next,
      reason: (reason == null || reason.trim().isEmpty) ? null : reason.trim(),
      createdAt: _clock(),
    ));
  }

  Organizer _withCount(Organizer o) =>
      o.copyWith(tournamentCount: _tournaments.where((t) => t.organizerId == o.id).length);

  // ---- dashboard -------------------------------------------------------------
  @override
  Future<DashboardData> dashboard(AdminSession? s) => _run(s, (_) {
        int count(bool Function(Tournament) f) => _tournaments.where(f).length;
        final pending = _tournaments.where((t) => t.status == TournamentStatus.pendingApproval).toList()
          ..sort((a, b) => a.submittedAt.compareTo(b.submittedAt));
        final users = List.of(_users)..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        final orgs = List.of(_organizers)..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        final reps = List.of(_reports)..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
        return DashboardData(
          totalUsers: _users.length,
          totalOrganizers: _organizers.length,
          totalTournaments: _tournaments.length,
          pendingTournaments: pending.length,
          publishedTournaments: count((t) => t.status == TournamentStatus.published),
          rejectedTournaments: count((t) => t.status == TournamentStatus.rejected),
          blockedUsers: _users.where((u) => u.status == AccountStatus.blocked).length,
          blockedOrganizers: _organizers.where((o) => o.status == AccountStatus.blocked).length,
          totalReports: _reports.length,
          pendingReports: _reports.where((r) => r.status == ReportStatus.pending).length,
          pendingList: pending.take(5).toList(),
          recentUsers: users.take(5).toList(),
          recentOrganizers: orgs.take(5).map(_withCount).toList(),
          recentReports: reps.take(5).toList(),
        );
      });

  // ---- tournaments -----------------------------------------------------------
  @override
  Future<PageResult<Tournament>> tournaments(AdminSession? s,
          {int page = 1, int pageSize = 10, String search = '', TournamentStatus? status}) =>
      _run(s, (_) {
        final list = _tournaments
            .where((t) => status == null || t.status == status)
            .where((t) => _has(search, [t.name, t.id, t.organizerName, t.district, t.upazila, t.sport]))
            .toList();
        final oldestFirst = status == TournamentStatus.pendingApproval;
        list.sort((a, b) => oldestFirst ? a.submittedAt.compareTo(b.submittedAt) : b.submittedAt.compareTo(a.submittedAt));
        return _page(list, page, pageSize);
      });

  int _tIndex(String id) {
    final i = _tournaments.indexWhere((t) => t.id == id);
    if (i < 0) throw const NotFoundException('err_tournament_nf');
    return i;
  }

  @override
  Future<Tournament> tournamentDetail(AdminSession? s, String id) => _run(s, (_) => _tournaments[_tIndex(id)]);

  void _validateForApproval(Tournament t) {
    if (t.name.trim().isEmpty) throw const ValidationException('err_invalid_data', 'name');
    if (t.organizerId.isEmpty) throw const ValidationException('err_invalid_data', 'organizer');
    if (t.district.trim().isEmpty) throw const ValidationException('err_invalid_data', 'district');
    if (t.regEnd.isBefore(t.regStart)) throw const ValidationException('err_invalid_data', 'registration dates');
    if (t.endDate.isBefore(t.startDate)) throw const ValidationException('err_invalid_data', 'tournament dates');
  }

  @override
  Future<Tournament> approveTournament(AdminSession? s, String id, {required int expectedVersion}) =>
      _run(s, (admin) {
        final i = _tIndex(id);
        final t = _tournaments[i];
        if (t.status == TournamentStatus.published) throw const AlreadyDoneException('err_already_approved');
        if (t.status != TournamentStatus.pendingApproval) throw const InvalidTransitionException();
        if (t.version != expectedVersion) throw const ConcurrentActionException();
        _validateForApproval(t);
        final updated = t.copyWith(
          status: TournamentStatus.published,
          version: t.version + 1,
          approvedBy: admin.id,
          approvedAt: _clock(),
        );
        _tournaments[i] = updated;
        _log(admin, AdminActionType.tournamentApproved, 'tournament', t.id, t.name, t.status.name,
            updated.status.name, null);
        return updated;
      });

  @override
  Future<Tournament> rejectTournament(AdminSession? s, String id,
          {required String reason, required int expectedVersion}) =>
      _run(s, (admin) {
        final i = _tIndex(id);
        final t = _tournaments[i];
        if (t.status == TournamentStatus.rejected) throw const AlreadyDoneException('err_already_rejected');
        if (t.status != TournamentStatus.pendingApproval) throw const InvalidTransitionException();
        if (t.version != expectedVersion) throw const ConcurrentActionException();
        final r = reason.trim();
        if (AdminPolicy.rejectionReasonRequired && r.length < AdminPolicy.minReasonLength) {
          throw const ValidationException('err_reason_required');
        }
        final updated = t.copyWith(
          status: TournamentStatus.rejected,
          version: t.version + 1,
          rejectionReason: r,
        );
        _tournaments[i] = updated;
        _log(admin, AdminActionType.tournamentRejected, 'tournament', t.id, t.name, t.status.name,
            updated.status.name, r);
        return updated;
      });

  // ---- users -----------------------------------------------------------------
  bool _accountFilter(AccountFilter f, AccountStatus st, DateTime created) {
    switch (f) {
      case AccountFilter.all:
        return true;
      case AccountFilter.active:
        return st == AccountStatus.active;
      case AccountFilter.blocked:
        return st == AccountStatus.blocked;
      case AccountFilter.recent:
        return _isRecent(created);
    }
  }

  @override
  Future<PageResult<AdminUser>> users(AdminSession? s,
          {int page = 1,
          int pageSize = 10,
          String search = '',
          AccountFilter filter = AccountFilter.all,
          String? location,
          AppRole? role}) =>
      _run(s, (_) {
        final list = _users
            .where((u) => _accountFilter(filter, u.status, u.createdAt))
            .where((u) => location == null || u.location == location)
            .where((u) => role == null || u.role == role)
            .where((u) => _has(search, [u.name, u.id, u.phone, u.location]))
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return _page(list, page, pageSize);
      });

  int _uIndex(String id) {
    final i = _users.indexWhere((u) => u.id == id);
    if (i < 0) throw const NotFoundException('err_user_nf');
    return i;
  }

  @override
  Future<UserDetail> userDetail(AdminSession? s, String id) => _run(s, (_) {
        final u = _users[_uIndex(id)];
        final org = _find(_organizers, (o) => o.userId == u.id);
        final created = org == null ? <Tournament>[] : _tournaments.where((t) => t.organizerId == org.id).toList();
        return UserDetail(user: u, createdTournaments: created, organizer: org == null ? null : _withCount(org));
      });

  @override
  Future<AdminUser> setUserBlocked(AdminSession? s, String id, {required bool blocked, String? reason}) =>
      _run(s, (admin) {
        final i = _uIndex(id);
        final u = _users[i];
        if (blocked) {
          if (u.id == admin.id) throw const ValidationException('err_self_block');
          if (u.status == AccountStatus.blocked) throw const AlreadyDoneException('err_already_blocked');
          final activeAdmins =
              _users.where((x) => x.role == AppRole.admin && x.status == AccountStatus.active).length;
          if (u.role == AppRole.admin && activeAdmins <= 1) throw const ValidationException('err_last_admin');
        } else if (u.status == AccountStatus.active) {
          throw const AlreadyDoneException('err_already_active');
        }
        final next = blocked ? AccountStatus.blocked : AccountStatus.active;
        final updated = u.copyWith(status: next);
        _users[i] = updated; // only the status changes; no tournament/team data is touched
        _log(admin, blocked ? AdminActionType.userBlocked : AdminActionType.userUnblocked, 'user', u.id, u.name,
            u.status.name, next.name, reason);
        return updated;
      });

  // ---- organizers ------------------------------------------------------------
  @override
  Future<PageResult<Organizer>> organizers(AdminSession? s,
          {int page = 1,
          int pageSize = 10,
          String search = '',
          AccountFilter filter = AccountFilter.all,
          String? location}) =>
      _run(s, (_) {
        final list = _organizers
            .where((o) => _accountFilter(filter, o.status, o.createdAt))
            .where((o) => location == null || o.location == location)
            .where((o) => _has(search, [o.name, o.id, o.phone, o.location, o.orgName]))
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        final r = _page(list, page, pageSize);
        return PageResult(items: r.items.map(_withCount).toList(), total: r.total, page: r.page, pageSize: r.pageSize);
      });

  int _oIndex(String id) {
    final i = _organizers.indexWhere((o) => o.id == id);
    if (i < 0) throw const NotFoundException('err_organizer_nf');
    return i;
  }

  @override
  Future<OrganizerDetail> organizerDetail(AdminSession? s, String id) => _run(s, (_) {
        final o = _organizers[_oIndex(id)];
        final ts = _tournaments.where((t) => t.organizerId == o.id).toList()
          ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
        final summary = <TournamentStatus, int>{};
        for (final t in ts) {
          summary[t.status] = (summary[t.status] ?? 0) + 1;
        }
        return OrganizerDetail(organizer: _withCount(o), tournaments: ts, statusSummary: summary);
      });

  @override
  Future<Organizer> setOrganizerBlocked(AdminSession? s, String id, {required bool blocked, String? reason}) =>
      _run(s, (admin) {
        final i = _oIndex(id);
        final o = _organizers[i];
        if (blocked && o.status == AccountStatus.blocked) throw const AlreadyDoneException('err_already_blocked');
        if (!blocked && o.status == AccountStatus.active) throw const AlreadyDoneException('err_already_active');
        final next = blocked ? AccountStatus.blocked : AccountStatus.active;
        _organizers[i] = o.copyWith(status: next);
        _log(admin, blocked ? AdminActionType.organizerBlocked : AdminActionType.organizerUnblocked, 'organizer',
            o.id, o.name, o.status.name, next.name, reason);
        return _withCount(_organizers[i]);
      });

  /// Business rule helper: an organizer whose privilege is blocked must not be
  /// allowed to create/submit new tournaments. Call this from your existing
  /// "create tournament" flow (and enforce it again on the backend).
  bool canOrganizerCreateTournaments(String organizerId) {
    final o = _find(_organizers, (e) => e.id == organizerId);
    if (o == null || o.status == AccountStatus.blocked) return false;
    final u = _find(_users, (e) => e.id == o.userId);
    return u != null && u.status == AccountStatus.active;
  }

  // ---- reports (read only) ---------------------------------------------------
  @override
  Future<PageResult<Report>> reports(AdminSession? s,
          {int page = 1,
          int pageSize = 10,
          String search = '',
          ReportType? type,
          ReportStatus? status,
          int? periodDays}) =>
      _run(s, (_) {
        final now = _clock();
        final list = _reports
            .where((r) => type == null || r.type == type)
            .where((r) => status == null || r.status == status)
            .where((r) => periodDays == null || now.difference(r.submittedAt).inDays < periodDays)
            .where((r) => _has(search, [r.id, r.reportedEntityId, r.reportedEntityName]))
            .toList()
          ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
        return _page(list, page, pageSize);
      });

  @override
  Future<ReportDetail> reportDetail(AdminSession? s, String id) => _run(s, (_) {
        final r = _find(_reports, (e) => e.id == id);
        if (r == null) throw const NotFoundException('err_report_nf');
        return ReportDetail(
          report: r,
          tournament: r.type == ReportType.tournament ? _find(_tournaments, (t) => t.id == r.reportedEntityId) : null,
          user: r.type == ReportType.user ? _find(_users, (u) => u.id == r.reportedEntityId) : null,
        );
      });

  // ---- action log --------------------------------------------------------------
  @override
  Future<PageResult<AdminActionLog>> actionLogs(AdminSession? s,
          {int page = 1, int pageSize = 10, String search = '', AdminActionType? action}) =>
      _run(s, (_) {
        final list = _logs
            .where((l) => action == null || l.actionType == action)
            .where((l) => _has(search, [l.adminId, l.adminName, l.targetId, l.targetName, l.reason]))
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return _page(list, page, pageSize);
      });

  @override
  Future<List<String>> locations(AdminSession? s) => _run(s, (_) {
        final set = <String>{..._users.map((u) => u.location), ..._organizers.map((o) => o.location)}
          ..removeWhere((e) => e.isEmpty);
        return set.toList()..sort();
      });
}
