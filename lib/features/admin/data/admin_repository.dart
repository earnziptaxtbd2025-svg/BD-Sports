import '../models/admin_models.dart';

/// Business policy knobs (rejection reason policy etc.).
class AdminPolicy {
  static const bool rejectionReasonRequired = true;
  static const int minReasonLength = 5;
}

/// Every method receives the caller's [AdminSession] and MUST authorise it
/// itself (hiding buttons in the UI is never treated as security). A real
/// backend implementation must do the same server-side and return 401/403.
abstract class AdminRepository {
  /// True when the data is built-in demo data (the UI shows a banner).
  bool get isDemo;

  Future<DashboardData> dashboard(AdminSession? s);

  Future<PageResult<Tournament>> tournaments(AdminSession? s,
      {int page = 1, int pageSize = 10, String search = '', TournamentStatus? status});
  Future<Tournament> tournamentDetail(AdminSession? s, String id);
  Future<Tournament> approveTournament(AdminSession? s, String id, {required int expectedVersion});
  Future<Tournament> rejectTournament(AdminSession? s, String id,
      {required String reason, required int expectedVersion});

  Future<PageResult<AdminUser>> users(AdminSession? s,
      {int page = 1,
      int pageSize = 10,
      String search = '',
      AccountFilter filter = AccountFilter.all,
      String? location,
      AppRole? role});
  Future<UserDetail> userDetail(AdminSession? s, String id);
  Future<AdminUser> setUserBlocked(AdminSession? s, String id, {required bool blocked, String? reason});

  Future<PageResult<Organizer>> organizers(AdminSession? s,
      {int page = 1,
      int pageSize = 10,
      String search = '',
      AccountFilter filter = AccountFilter.all,
      String? location});
  Future<OrganizerDetail> organizerDetail(AdminSession? s, String id);
  Future<Organizer> setOrganizerBlocked(AdminSession? s, String id, {required bool blocked, String? reason});

  Future<PageResult<Report>> reports(AdminSession? s,
      {int page = 1,
      int pageSize = 10,
      String search = '',
      ReportType? type,
      ReportStatus? status,
      int? periodDays});
  Future<ReportDetail> reportDetail(AdminSession? s, String id);

  Future<PageResult<AdminActionLog>> actionLogs(AdminSession? s,
      {int page = 1, int pageSize = 10, String search = '', AdminActionType? action});

  Future<List<String>> locations(AdminSession? s);
}
