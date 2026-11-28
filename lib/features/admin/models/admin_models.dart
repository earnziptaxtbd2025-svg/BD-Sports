import 'package:flutter/foundation.dart';

// NOTE: map these enums to your project's existing role / status enums in ONE
// place (see docs/INTEGRATION.md). No status was invented beyond the standard
// tournament workflow: draft -> pendingApproval -> published / rejected.

enum AppRole { admin, organizer, player, viewer }

enum AccountStatus { active, blocked }

enum AccountFilter { all, active, blocked, recent }

enum TournamentStatus { draft, pendingApproval, published, rejected, cancelled }

enum ReportType { tournament, user }

enum ReportStatus { pending, reviewed, dismissed }

enum AdminActionType {
  tournamentApproved,
  tournamentRejected,
  userBlocked,
  userUnblocked,
  organizerBlocked,
  organizerUnblocked,
}

String maskPhone(String? p) {
  if (p == null || p.isEmpty) return '—';
  if (p.length <= 6) return '***';
  return '${p.substring(0, 3)}****${p.substring(p.length - 4)}';
}

@immutable
class AdminSession {
  const AdminSession({
    required this.userId,
    required this.role,
    this.isBlocked = false,
    this.canViewFullContact = false,
  });
  final String userId;
  final AppRole role;
  final bool isBlocked;

  /// Permission-based contact visibility (phone numbers are masked otherwise).
  final bool canViewFullContact;

  String contact(String? phone) => canViewFullContact ? (phone ?? '—') : maskPhone(phone);
}

@immutable
class AdminUser {
  const AdminUser({
    required this.id,
    required this.name,
    required this.phone,
    required this.role,
    required this.status,
    required this.location,
    required this.createdAt,
    this.avatarUrl,
  });
  final String id;
  final String name;
  final String phone;
  final AppRole role;
  final AccountStatus status;
  final String location;
  final DateTime createdAt;
  final String? avatarUrl;

  AdminUser copyWith({AccountStatus? status}) => AdminUser(
        id: id,
        name: name,
        phone: phone,
        role: role,
        status: status ?? this.status,
        location: location,
        createdAt: createdAt,
        avatarUrl: avatarUrl,
      );
}

@immutable
class Organizer {
  const Organizer({
    required this.id,
    required this.userId,
    required this.name,
    required this.phone,
    required this.location,
    required this.createdAt,
    required this.status,
    this.orgName,
    this.logoUrl,
    this.tournamentCount = 0,
  });
  final String id;
  final String userId;
  final String name;
  final String? orgName;
  final String phone;
  final String location;
  final DateTime createdAt;

  /// Organizer privilege status (blocked = cannot run new tournaments).
  final AccountStatus status;
  final String? logoUrl;
  final int tournamentCount;

  Organizer copyWith({AccountStatus? status, int? tournamentCount}) => Organizer(
        id: id,
        userId: userId,
        name: name,
        phone: phone,
        location: location,
        createdAt: createdAt,
        status: status ?? this.status,
        orgName: orgName,
        logoUrl: logoUrl,
        tournamentCount: tournamentCount ?? this.tournamentCount,
      );
}

@immutable
class Tournament {
  const Tournament({
    required this.id,
    required this.name,
    required this.sport,
    required this.organizerId,
    required this.organizerName,
    required this.organizerPhone,
    required this.division,
    required this.district,
    required this.upazila,
    required this.regStart,
    required this.regEnd,
    required this.startDate,
    required this.endDate,
    required this.regFee,
    required this.status,
    required this.submittedAt,
    this.description = '',
    this.posterUrl,
    this.logoUrl,
    this.union,
    this.village,
    this.groundName,
    this.mapLink,
    this.format,
    this.teamLimit,
    this.ageLimit,
    this.matchTime,
    this.championPrize,
    this.runnerUpPrize,
    this.thirdPrize,
    this.individualAwards,
    this.version = 1,
    this.approvedBy,
    this.approvedAt,
    this.rejectionReason,
    this.previousDecision,
  });

  final String id;
  final String name;
  final String sport;
  final String description;
  final String? posterUrl;
  final String? logoUrl;
  final String organizerId;
  final String organizerName;
  final String organizerPhone;
  final String division;
  final String district;
  final String upazila;
  final String? union;
  final String? village;
  final String? groundName;
  final String? mapLink;
  final String? format;
  final int? teamLimit;
  final String? ageLimit;
  final String? matchTime;
  final DateTime regStart;
  final DateTime regEnd;
  final DateTime startDate;
  final DateTime endDate;
  final int regFee;
  final String? championPrize;
  final String? runnerUpPrize;
  final String? thirdPrize;
  final String? individualAwards;
  final TournamentStatus status;
  final DateTime submittedAt;

  /// Optimistic-lock counter; incremented on every admin decision.
  final int version;
  final String? approvedBy;
  final DateTime? approvedAt;
  final String? rejectionReason;
  final String? previousDecision;

  String get locationLabel =>
      [village, union, upazila, district].where((e) => e != null && e.isNotEmpty).join(', ');

  Tournament copyWith({
    TournamentStatus? status,
    int? version,
    String? approvedBy,
    DateTime? approvedAt,
    String? rejectionReason,
  }) =>
      Tournament(
        id: id,
        name: name,
        sport: sport,
        organizerId: organizerId,
        organizerName: organizerName,
        organizerPhone: organizerPhone,
        division: division,
        district: district,
        upazila: upazila,
        regStart: regStart,
        regEnd: regEnd,
        startDate: startDate,
        endDate: endDate,
        regFee: regFee,
        status: status ?? this.status,
        submittedAt: submittedAt,
        description: description,
        posterUrl: posterUrl,
        logoUrl: logoUrl,
        union: union,
        village: village,
        groundName: groundName,
        mapLink: mapLink,
        format: format,
        teamLimit: teamLimit,
        ageLimit: ageLimit,
        matchTime: matchTime,
        championPrize: championPrize,
        runnerUpPrize: runnerUpPrize,
        thirdPrize: thirdPrize,
        individualAwards: individualAwards,
        version: version ?? this.version,
        approvedBy: approvedBy ?? this.approvedBy,
        approvedAt: approvedAt ?? this.approvedAt,
        rejectionReason: rejectionReason ?? this.rejectionReason,
        previousDecision: previousDecision,
      );
}

@immutable
class Report {
  const Report({
    required this.id,
    required this.type,
    required this.reportedEntityId,
    required this.reportedEntityName,
    required this.reporterId,
    required this.reporterName,
    required this.reporterPhone,
    required this.description,
    required this.submittedAt,
    required this.status,
  });
  final String id;
  final ReportType type;
  final String reportedEntityId;
  final String reportedEntityName;
  final String reporterId;
  final String reporterName;
  final String reporterPhone;
  final String description;
  final DateTime submittedAt;
  final ReportStatus status;
}

@immutable
class AdminActionLog {
  const AdminActionLog({
    required this.id,
    required this.adminId,
    required this.adminName,
    required this.actionType,
    required this.targetType,
    required this.targetId,
    required this.targetName,
    required this.previousStatus,
    required this.newStatus,
    required this.createdAt,
    this.reason,
  });
  final String id;
  final String adminId;
  final String adminName;
  final AdminActionType actionType;
  final String targetType; // 'tournament' | 'user' | 'organizer'
  final String targetId;
  final String targetName;
  final String previousStatus;
  final String newStatus;
  final String? reason;
  final DateTime createdAt;
}

@immutable
class PageResult<T> {
  const PageResult({required this.items, required this.total, required this.page, required this.pageSize});
  final List<T> items;
  final int total;
  final int page;
  final int pageSize;
}

@immutable
class DashboardData {
  const DashboardData({
    required this.totalUsers,
    required this.totalOrganizers,
    required this.totalTournaments,
    required this.pendingTournaments,
    required this.publishedTournaments,
    required this.rejectedTournaments,
    required this.blockedUsers,
    required this.blockedOrganizers,
    required this.totalReports,
    required this.pendingReports,
    required this.pendingList,
    required this.recentUsers,
    required this.recentOrganizers,
    required this.recentReports,
  });
  final int totalUsers;
  final int totalOrganizers;
  final int totalTournaments;
  final int pendingTournaments;
  final int publishedTournaments;
  final int rejectedTournaments;
  final int blockedUsers;
  final int blockedOrganizers;
  final int totalReports;
  final int pendingReports;
  final List<Tournament> pendingList;
  final List<AdminUser> recentUsers;
  final List<Organizer> recentOrganizers;
  final List<Report> recentReports;
}

@immutable
class UserDetail {
  const UserDetail({required this.user, required this.createdTournaments, this.organizer});
  final AdminUser user;
  final List<Tournament> createdTournaments;
  final Organizer? organizer;
}

@immutable
class OrganizerDetail {
  const OrganizerDetail({required this.organizer, required this.tournaments, required this.statusSummary});
  final Organizer organizer;
  final List<Tournament> tournaments;
  final Map<TournamentStatus, int> statusSummary;
}

@immutable
class ReportDetail {
  const ReportDetail({required this.report, this.tournament, this.user});
  final Report report;
  final Tournament? tournament;
  final AdminUser? user;
}
