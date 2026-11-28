import 'package:flutter_test/flutter_test.dart';

import 'package:bd_sports/features/admin/data/demo_seed.dart';
import 'package:bd_sports/features/admin/data/in_memory_admin_repository.dart';
import 'package:bd_sports/features/admin/l10n/admin_strings.dart';
import 'package:bd_sports/features/admin/models/admin_exceptions.dart';
import 'package:bd_sports/features/admin/models/admin_models.dart';

// Replace YOUR_APP with the `name:` in your pubspec.yaml.

InMemoryAdminRepository repo() => DemoSeed.repository(latency: Duration.zero);
const admin = DemoSeed.adminSession;

Future<Tournament> firstWith(InMemoryAdminRepository r, TournamentStatus st) async =>
    (await r.tournaments(admin, status: st, pageSize: 100)).items.first;

void main() {
  group('security', () {
    test('no session -> 401', () {
      expect(repo().dashboard(null), throwsA(isA<UnauthorizedException>()));
    });
    test('player / organizer / viewer sessions -> 403 on every area', () async {
      final r = repo();
      for (final role in [AppRole.player, AppRole.organizer, AppRole.viewer]) {
        final s = AdminSession(userId: 'adm-1', role: role);
        expect(r.dashboard(s), throwsA(isA<ForbiddenException>()));
        expect(r.users(s), throwsA(isA<ForbiddenException>()));
        expect(r.organizers(s), throwsA(isA<ForbiddenException>()));
        expect(r.reports(s), throwsA(isA<ForbiddenException>()));
        expect(r.actionLogs(s), throwsA(isA<ForbiddenException>()));
      }
    });
    test('forged admin session for a non-admin user id -> 403', () {
      final s = const AdminSession(userId: 'usr-1', role: AppRole.admin);
      expect(repo().tournaments(s), throwsA(isA<ForbiddenException>()));
    });
    test('non-admin cannot approve / reject / block', () async {
      final r = repo();
      final t = await firstWith(r, TournamentStatus.pendingApproval);
      const s = AdminSession(userId: 'org-user-1', role: AppRole.organizer);
      expect(r.approveTournament(s, t.id, expectedVersion: t.version), throwsA(isA<ForbiddenException>()));
      expect(r.rejectTournament(s, t.id, reason: 'something', expectedVersion: t.version), throwsA(isA<ForbiddenException>()));
      expect(r.setUserBlocked(s, 'usr-2', blocked: true), throwsA(isA<ForbiddenException>()));
    });
    test('a blocked admin loses access immediately', () async {
      final r = repo();
      await r.setUserBlocked(admin, 'adm-2', blocked: true);
      const s2 = AdminSession(userId: 'adm-2', role: AppRole.admin);
      expect(r.dashboard(s2), throwsA(isA<ForbiddenException>()));
    });
  });

  group('tournament approval', () {
    test('approve pending -> published, versioned, logged', () async {
      final r = repo();
      final t = await firstWith(r, TournamentStatus.pendingApproval);
      final u = await r.approveTournament(admin, t.id, expectedVersion: t.version);
      expect(u.status, TournamentStatus.published);
      expect(u.version, t.version + 1);
      expect(u.approvedBy, 'adm-1');
      final logs = await r.actionLogs(admin);
      expect(logs.items.first.actionType, AdminActionType.tournamentApproved);
      expect(logs.items.first.previousStatus, 'pendingApproval');
      expect(logs.items.first.newStatus, 'published');
    });
    test('duplicate approval blocked', () async {
      final r = repo();
      final t = await firstWith(r, TournamentStatus.pendingApproval);
      await r.approveTournament(admin, t.id, expectedVersion: t.version);
      expect(r.approveTournament(admin, t.id, expectedVersion: t.version + 1), throwsA(isA<AlreadyDoneException>()));
    });
    test('cancelled / draft cannot be approved', () async {
      final r = repo();
      final c = await firstWith(r, TournamentStatus.cancelled);
      expect(r.approveTournament(admin, c.id, expectedVersion: c.version), throwsA(isA<InvalidTransitionException>()));
      final d = await firstWith(r, TournamentStatus.draft);
      expect(r.approveTournament(admin, d.id, expectedVersion: d.version), throwsA(isA<InvalidTransitionException>()));
    });
    test('stale version -> concurrent action error, nothing changes', () async {
      final r = repo();
      final t = await firstWith(r, TournamentStatus.pendingApproval);
      expect(r.approveTournament(admin, t.id, expectedVersion: t.version + 5), throwsA(isA<ConcurrentActionException>()));
      expect((await r.tournamentDetail(admin, t.id)).status, TournamentStatus.pendingApproval);
    });
    test('reject needs a reason; reason is stored', () async {
      final r = repo();
      final t = await firstWith(r, TournamentStatus.pendingApproval);
      expect(r.rejectTournament(admin, t.id, reason: '  ', expectedVersion: t.version), throwsA(isA<ValidationException>()));
      final u = await r.rejectTournament(admin, t.id, reason: 'Ground details missing', expectedVersion: t.version);
      expect(u.status, TournamentStatus.rejected);
      expect(u.rejectionReason, 'Ground details missing');
      expect((await r.actionLogs(admin)).items.first.reason, 'Ground details missing');
    });
    test('unknown id -> not found', () {
      expect(repo().tournamentDetail(admin, 'nope'), throwsA(isA<NotFoundException>()));
    });
    test('pending filter returns only pending, paginated server-side', () async {
      final r = repo();
      final p1 = await r.tournaments(admin, status: TournamentStatus.pendingApproval, pageSize: 3);
      expect(p1.items.length, 3);
      expect(p1.total, greaterThan(3));
      expect(p1.items.every((t) => t.status == TournamentStatus.pendingApproval), isTrue);
    });
  });

  group('users & organizers', () {
    test('search by name / id / phone, filter blocked', () async {
      final r = repo();
      final byId = await r.users(admin, search: 'usr-5');
      expect(byId.items.any((u) => u.id == 'usr-5'), isTrue);
      final u = r.allUsers.firstWhere((x) => x.id == 'usr-7');
      expect((await r.users(admin, search: u.phone)).items.first.id, 'usr-7');
      final blocked = await r.users(admin, filter: AccountFilter.blocked, pageSize: 100);
      expect(blocked.items.every((x) => x.status == AccountStatus.blocked), isTrue);
    });
    test('block / unblock keeps tournament data intact and logs both', () async {
      final r = repo();
      final before = r.allTournaments.length;
      await r.setUserBlocked(admin, 'org-user-1', blocked: true, reason: 'spam');
      expect(r.allUsers.firstWhere((x) => x.id == 'org-user-1').status, AccountStatus.blocked);
      expect(r.allTournaments.length, before);
      await r.setUserBlocked(admin, 'org-user-1', blocked: false);
      final logs = await r.actionLogs(admin);
      expect(logs.items.map((l) => l.actionType), containsAll([AdminActionType.userBlocked, AdminActionType.userUnblocked]));
    });
    test('already blocked / already active / self-block rejected', () async {
      final r = repo();
      await r.setUserBlocked(admin, 'usr-1', blocked: true);
      expect(r.setUserBlocked(admin, 'usr-1', blocked: true), throwsA(isA<AlreadyDoneException>()));
      expect(r.setUserBlocked(admin, 'usr-2', blocked: false), throwsA(isA<AlreadyDoneException>()));
      expect(r.setUserBlocked(admin, 'adm-1', blocked: true), throwsA(isA<ValidationException>()));
    });
    test('organizer list has counts; block/unblock keeps tournaments', () async {
      final r = repo();
      final before = r.allTournaments.length;
      final list = await r.organizers(admin, pageSize: 100);
      expect(list.items.fold<int>(0, (a, o) => a + o.tournamentCount), before);
      await r.setOrganizerBlocked(admin, 'org-1', blocked: true);
      expect(r.canOrganizerCreateTournaments('org-1'), isFalse);
      await r.setOrganizerBlocked(admin, 'org-1', blocked: false);
      expect(r.canOrganizerCreateTournaments('org-1'), isTrue);
      expect(r.allTournaments.length, before);
      final d = await r.organizerDetail(admin, 'org-1');
      expect(d.tournaments.length, d.statusSummary.values.fold<int>(0, (a, b) => a + b));
    });
  });

  group('reports (read only)', () {
    test('list, filter, search, detail', () async {
      final r = repo();
      final all = await r.reports(admin, pageSize: 100);
      expect(all.total, 15);
      final t = await r.reports(admin, type: ReportType.tournament, pageSize: 100);
      expect(t.items.every((x) => x.type == ReportType.tournament), isTrue);
      final p = await r.reports(admin, status: ReportStatus.pending, pageSize: 100);
      expect(p.items.every((x) => x.status == ReportStatus.pending), isTrue);
      expect((await r.reports(admin, search: 'rep-3')).items.first.id, 'rep-3');
      final d = await r.reportDetail(admin, 'rep-1');
      expect(d.tournament, isNotNull);
      expect(r.reportDetail(admin, 'nope'), throwsA(isA<NotFoundException>()));
    });
  });

  group('dashboard', () {
    test('numbers are computed from data, not hard-coded', () async {
      final r = repo();
      final d = await r.dashboard(admin);
      expect(d.totalUsers, r.allUsers.length);
      expect(d.totalTournaments, r.allTournaments.length);
      expect(d.pendingTournaments, r.allTournaments.where((t) => t.status == TournamentStatus.pendingApproval).length);
      final t = await firstWith(r, TournamentStatus.pendingApproval);
      await r.approveTournament(admin, t.id, expectedVersion: t.version);
      expect((await r.dashboard(admin)).pendingTournaments, d.pendingTournaments - 1);
    });
  });

  test('English and Bangla string tables have identical keys', () {
    expect(S.en.keys.toSet(), S.bn.keys.toSet());
  });
}
