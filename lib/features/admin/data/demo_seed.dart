import '../models/admin_models.dart';
import 'in_memory_admin_repository.dart';

/// DEMO DATA ONLY. Used so the admin UI can run before the backend exists.
/// The dashboard shows a "demo data" banner whenever this repository is used.
/// Replace with your real repository (see docs/INTEGRATION.md).
class DemoSeed {
  static const AdminSession adminSession = AdminSession(userId: 'adm-1', role: AppRole.admin);

  static const _districts = ['Dhaka', 'Chattogram', 'Rajshahi', 'Khulna', 'Sylhet', 'Barishal', 'Rangpur', 'Mymensingh', 'Cumilla', 'Bogura'];
  static const _divisions = ['Dhaka', 'Chattogram', 'Rajshahi', 'Khulna', 'Sylhet', 'Barishal', 'Rangpur', 'Mymensingh', 'Chattogram', 'Rajshahi'];
  static const _names = ['রাকিব', 'সাকিব', 'তামিম', 'মুশফিক', 'রিয়াদ', 'নাসির', 'মিরাজ', 'তাসকিন', 'সৌম্য', 'লিটন', 'মুস্তাফিজ', 'আফিফ'];
  static const _surnames = ['হাসান', 'আহমেদ', 'ইসলাম', 'খান', 'হোসেন', 'রহমান', 'চৌধুরী', 'মিয়া'];

  static InMemoryAdminRepository repository({Duration latency = const Duration(milliseconds: 250), DateTime? now}) {
    final t0 = now ?? DateTime.now();
    String phone(int i) => '01${3 + i % 6}${(10000000 + i * 7919 % 89999999).toString().padLeft(8, '0')}';
    String name(int i) => '${_names[i % _names.length]} ${_surnames[(i * 3) % _surnames.length]}';

    final users = <AdminUser>[
      AdminUser(id: 'adm-1', name: 'Admin One', phone: '01700000001', role: AppRole.admin, status: AccountStatus.active, location: 'Dhaka', createdAt: t0.subtract(const Duration(days: 200))),
      AdminUser(id: 'adm-2', name: 'Admin Two', phone: '01700000002', role: AppRole.admin, status: AccountStatus.active, location: 'Dhaka', createdAt: t0.subtract(const Duration(days: 190))),
    ];
    final organizers = <Organizer>[];
    for (var i = 1; i <= 12; i++) {
      users.add(AdminUser(id: 'org-user-$i', name: name(i), phone: phone(i), role: AppRole.organizer, status: AccountStatus.active, location: _districts[i % 10], createdAt: t0.subtract(Duration(days: i * 9))));
      organizers.add(Organizer(id: 'org-$i', userId: 'org-user-$i', name: name(i), orgName: i.isEven ? 'Club ${_districts[i % 10]} Sports' : null, phone: phone(i), location: _districts[i % 10], createdAt: t0.subtract(Duration(days: i * 9)), status: i == 11 ? AccountStatus.blocked : AccountStatus.active));
    }
    for (var i = 1; i <= 36; i++) {
      users.add(AdminUser(id: 'usr-$i', name: name(i + 20), phone: phone(i + 40), role: i % 9 == 0 ? AppRole.viewer : AppRole.player, status: i % 13 == 0 ? AccountStatus.blocked : AccountStatus.active, location: _districts[(i * 3) % 10], createdAt: t0.subtract(Duration(days: i % 20, hours: i))));
    }

    const statuses = [
      TournamentStatus.pendingApproval, TournamentStatus.pendingApproval, TournamentStatus.published,
      TournamentStatus.rejected, TournamentStatus.pendingApproval, TournamentStatus.published,
      TournamentStatus.cancelled, TournamentStatus.draft,
    ];
    final tournaments = <Tournament>[];
    for (var i = 1; i <= 26; i++) {
      final org = organizers[i % organizers.length];
      final d = i % 10;
      final st = statuses[i % statuses.length];
      tournaments.add(Tournament(
        id: 't-$i',
        name: '${_districts[d]} ${i.isEven ? 'Premier Cup' : 'Village Champions'} $i',
        sport: i % 3 == 0 ? 'Cricket' : 'Football',
        description: 'Open grassroots tournament, season $i.',
        organizerId: org.id,
        organizerName: org.name,
        organizerPhone: org.phone,
        division: _divisions[d],
        district: _districts[d],
        upazila: 'Sadar',
        union: 'Union ${i % 5 + 1}',
        village: 'Village $i',
        groundName: 'Central Ground $i',
        mapLink: i % 4 == 0 ? 'https://maps.example/ground-$i' : null,
        format: i % 2 == 0 ? 'Knockout' : 'League + Knockout',
        teamLimit: 8 + (i % 4) * 4,
        ageLimit: i % 5 == 0 ? 'Under 21' : 'Open',
        matchTime: '3:00 PM',
        regStart: t0.add(Duration(days: i)),
        regEnd: t0.add(Duration(days: i + 10)),
        startDate: t0.add(Duration(days: i + 15)),
        endDate: t0.add(Duration(days: i + 25)),
        regFee: i % 6 == 0 ? 0 : 500 + i * 50,
        championPrize: '৳${10000 + i * 500}',
        runnerUpPrize: '৳${5000 + i * 250}',
        thirdPrize: i % 2 == 0 ? '৳2000' : null,
        individualAwards: 'Man of the Series',
        status: st,
        submittedAt: t0.subtract(Duration(hours: i * 7)),
        rejectionReason: st == TournamentStatus.rejected ? 'Poster and ground details are unclear.' : null,
        previousDecision: (i == 5 || i == 8) ? 'Rejected earlier: missing ground information.' : null,
        approvedBy: st == TournamentStatus.published ? 'adm-2' : null,
        approvedAt: st == TournamentStatus.published ? t0.subtract(Duration(hours: i * 3)) : null,
      ));
    }

    final reports = <Report>[];
    for (var i = 1; i <= 15; i++) {
      final isT = i.isOdd;
      final t = tournaments[i % tournaments.length];
      final u = users[10 + i];
      reports.add(Report(
        id: 'rep-$i',
        type: isT ? ReportType.tournament : ReportType.user,
        reportedEntityId: isT ? t.id : u.id,
        reportedEntityName: isT ? t.name : u.name,
        reporterId: 'usr-$i',
        reporterName: name(i + 5),
        reporterPhone: phone(i + 70),
        description: isT ? 'Fee collected outside the platform and dates keep changing.' : 'Abusive behaviour reported during a match.',
        submittedAt: t0.subtract(Duration(days: i * 2)),
        status: i % 4 == 0 ? ReportStatus.reviewed : (i % 7 == 0 ? ReportStatus.dismissed : ReportStatus.pending),
      ));
    }

    return InMemoryAdminRepository(users: users, organizers: organizers, tournaments: tournaments, reports: reports, latency: latency, clock: () => t0);
  }
}
