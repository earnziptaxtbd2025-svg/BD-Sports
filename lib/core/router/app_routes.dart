/// Paths of screens that are written by hand. Every other screen path comes from
/// `lib/core/navigation/screen_registry.dart`.
class AppRoutes {
  const AppRoutes._();

  static const String home = '/home';
  static const String explore = '/explore';
  static const String create = '/create';
  static const String mySports = '/my-sports';
  static const String profile = '/profile';
  static const String privacy = '/privacy';
  static const String language = '/profile/language';
  static const String appearance = '/profile/appearance';
  static const String verify = '/sign-in/verify';
  static const String welcome = '/welcome';
  static const String editProfile = '/profile/edit';
  static const String signIn = '/sign-in';
  static const String noAccess = '/no-access';
  static const String createTournament = '/create/tournament';
  static const String myTournaments = '/my-sports/tournaments';
  // Step 1.7: teams and registration
  static const String createTeam = '/create/team';
  static const String myTeams = '/my-sports/teams';
  static const String myRegistrations = '/my-sports/registrations';
  static const String tournamentRegister = '/t/:id/register';
  static const String manageTeams = '/t/:id/manage/teams';
  static const String teamDetail = '/team/:id';
  static const String teamSquad = '/team/:id/squad';
  static const String teamEdit = '/team/:id/edit';
  static String bracketPath(String id) => '/tournaments/$id/bracket';
  static String bracketManagePath(String id) => '/tournaments/$id/bracket/manage';
  static const String myReports = '/my-sports/reports';
  static const String adminReports = '/admin/reports';
  static const String adminReviews = '/admin/reviews';
  static const String devCricketPoints = '/dev/cricket-points';
  static String pointsTablePath(String id) => '/tournaments/$id/points';
  static String tournamentRegisterPath(String id) => '/t/$id/register';
  static String manageTeamsPath(String id) => '/t/$id/manage/teams';
  static String teamDetailPath(String id) => '/team/$id';
  static String teamSquadPath(String id) => '/team/$id/squad';
  static String teamEditPath(String id) => '/team/$id/edit';

  static const String tournamentDetail = '/t/:id';

  /// Address of one tournament, for example `/t/k7m2xq9d`.
  static String tournamentPath(String id) => '/t/$id';

  /// Developer tools (only registered when DEV_TOOLS is on).
  static const String devRoles = '/dev/roles';
  static const String devSync = '/dev/sync';
  static const String devLinks = '/dev/links';
  static const String devScreens = '/dev/screens';
  static const String devDesign = '/dev/design';
}
