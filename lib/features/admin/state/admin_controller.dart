import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/admin_repository.dart';
import '../models/admin_exceptions.dart';
import '../models/admin_models.dart';

enum LoadStatus { loading, data, empty, error }

/// Generic server-side-paginated list state: search (debounced), filters,
/// paging, stale-response protection and loading/empty/error states.
class PagedController<T> extends ChangeNotifier {
  PagedController({required this.fetch, this.pageSize = 10});

  final Future<PageResult<T>> Function(int page, int pageSize, String search, Map<String, String> filters) fetch;
  final int pageSize;

  LoadStatus status = LoadStatus.loading;
  List<T> items = const [];
  int page = 1;
  int total = 0;
  String search = '';
  final Map<String, String> filters = {};
  AdminException? error;
  bool loadedOnce = false;

  int _token = 0;
  bool _disposed = false;
  Timer? _debounce;

  int get totalPages => total == 0 ? 1 : (total + pageSize - 1) ~/ pageSize;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> ensureLoaded() async {
    if (!loadedOnce) await load();
  }

  Future<void> load() async {
    final token = ++_token;
    loadedOnce = true;
    status = LoadStatus.loading;
    error = null;
    _notify();
    try {
      final r = await fetch(page, pageSize, search, Map.of(filters));
      if (token != _token || _disposed) return;
      if (r.items.isEmpty && r.total > 0 && page > 1) {
        page = totalPagesFor(r.total);
        await load();
        return;
      }
      items = r.items;
      total = r.total;
      status = items.isEmpty ? LoadStatus.empty : LoadStatus.data;
    } on AdminException catch (e) {
      if (token != _token || _disposed) return;
      error = e;
      status = LoadStatus.error;
    } catch (_) {
      if (token != _token || _disposed) return;
      error = const NetworkAdminException();
      status = LoadStatus.error;
    }
    _notify();
  }

  int totalPagesFor(int t) => t == 0 ? 1 : (t + pageSize - 1) ~/ pageSize;

  void setSearch(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (q == search) return;
      search = q;
      page = 1;
      load();
    });
  }

  void setFilter(String key, String value) {
    if (filters[key] == value) return;
    filters[key] = value;
    page = 1;
    load();
  }

  void goTo(int p) {
    if (p < 1 || p > totalPages || p == page) return;
    page = p;
    load();
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    super.dispose();
  }
}

TournamentStatus? _tStatus(String? v) {
  switch (v) {
    case 'pending':
      return TournamentStatus.pendingApproval;
    case 'published':
      return TournamentStatus.published;
    case 'rejected':
      return TournamentStatus.rejected;
    default:
      return null;
  }
}

AccountFilter _acct(String? v) {
  for (final f in AccountFilter.values) {
    if (f.name == v) return f;
  }
  return AccountFilter.all;
}

String? _nz(String? v) => (v == null || v == 'all' || v.isEmpty) ? null : v;

T? _byName<T extends Enum>(List<T> values, String? v) {
  if (v == null || v == 'all') return null;
  for (final e in values) {
    if (e.name == v) return e;
  }
  return null;
}

class AdminController extends ChangeNotifier {
  AdminController({required this.repo, required this.session}) {
    tournaments = PagedController<Tournament>(
      fetch: (p, n, q, f) => repo.tournaments(session, page: p, pageSize: n, search: q, status: _tStatus(f['status'])),
    )..filters['status'] = 'pending';
    users = PagedController<AdminUser>(
      fetch: (p, n, q, f) => repo.users(session,
          page: p,
          pageSize: n,
          search: q,
          filter: _acct(f['filter']),
          location: _nz(f['location']),
          role: _byName(AppRole.values, f['role'])),
    );
    organizers = PagedController<Organizer>(
      fetch: (p, n, q, f) => repo.organizers(session,
          page: p, pageSize: n, search: q, filter: _acct(f['filter']), location: _nz(f['location'])),
    );
    reports = PagedController<Report>(
      fetch: (p, n, q, f) => repo.reports(session,
          page: p,
          pageSize: n,
          search: q,
          type: _byName(ReportType.values, f['type']),
          status: _byName(ReportStatus.values, f['status']),
          periodDays: int.tryParse(f['period'] ?? '')),
    );
    logs = PagedController<AdminActionLog>(
      fetch: (p, n, q, f) =>
          repo.actionLogs(session, page: p, pageSize: n, search: q, action: _byName(AdminActionType.values, f['action'])),
    );
  }

  final AdminRepository repo;
  final AdminSession session;

  late final PagedController<Tournament> tournaments;
  late final PagedController<AdminUser> users;
  late final PagedController<Organizer> organizers;
  late final PagedController<Report> reports;
  late final PagedController<AdminActionLog> logs;

  LoadStatus dashStatus = LoadStatus.loading;
  DashboardData? dashboard;
  AdminException? dashError;
  List<String> locations = const [];
  bool _disposed = false;
  final Set<String> _busy = {};

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> loadDashboard() async {
    dashStatus = LoadStatus.loading;
    dashError = null;
    _notify();
    try {
      final d = await repo.dashboard(session);
      if (_disposed) return;
      dashboard = d;
      dashStatus = (d.totalUsers == 0 && d.totalTournaments == 0 && d.totalOrganizers == 0)
          ? LoadStatus.empty
          : LoadStatus.data;
    } on AdminException catch (e) {
      dashError = e;
      dashStatus = LoadStatus.error;
    } catch (_) {
      dashError = const NetworkAdminException();
      dashStatus = LoadStatus.error;
    }
    _notify();
  }

  Future<void> loadLocations() async {
    if (locations.isNotEmpty) return;
    try {
      locations = await repo.locations(session);
      _notify();
    } catch (_) {/* filter simply stays empty */}
  }

  bool isBusy(String key) => _busy.contains(key);

  Future<void> refreshAll() async {
    await Future.wait<void>([
      loadDashboard(),
      if (tournaments.loadedOnce) tournaments.load(),
      if (users.loadedOnce) users.load(),
      if (organizers.loadedOnce) organizers.load(),
      if (reports.loadedOnce) reports.load(),
      if (logs.loadedOnce) logs.load(),
    ]);
  }

  /// Runs a mutation; returns null on success or the error. Duplicate taps on
  /// the same target are ignored while a request is in flight.
  Future<AdminException?> _act(String key, Future<void> Function() body) async {
    if (_busy.contains(key)) return const ValidationException('err_busy');
    _busy.add(key);
    _notify();
    AdminException? err;
    try {
      await body();
    } on AdminException catch (e) {
      err = e;
    } catch (_) {
      err = const ServerAdminException();
    }
    _busy.remove(key);
    await refreshAll(); // always refresh: after a conflict the list must show the truth
    _notify();
    return err;
  }

  Future<AdminException?> approve(Tournament t) =>
      _act('t:${t.id}', () => repo.approveTournament(session, t.id, expectedVersion: t.version));

  Future<AdminException?> reject(Tournament t, String reason) =>
      _act('t:${t.id}', () => repo.rejectTournament(session, t.id, reason: reason, expectedVersion: t.version));

  Future<AdminException?> setUserBlocked(String id, bool blocked, String? reason) =>
      _act('u:$id', () => repo.setUserBlocked(session, id, blocked: blocked, reason: reason));

  Future<AdminException?> setOrganizerBlocked(String id, bool blocked, String? reason) =>
      _act('o:$id', () => repo.setOrganizerBlocked(session, id, blocked: blocked, reason: reason));

  @override
  void dispose() {
    _disposed = true;
    tournaments.dispose();
    users.dispose();
    organizers.dispose();
    reports.dispose();
    logs.dispose();
    super.dispose();
  }
}
