import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/data/demo_seed.dart';
import '../../features/cricket_points/presentation/cricket_points_demo_page.dart';
import '../../features/knockout/presentation/knockout_route_pages.dart';
import '../../features/notifications/presentation/notifications_route_page.dart';
import '../../features/safety/safety.dart';
import '../widgets/service_not_connected_page.dart';
import '../../features/admin/models/admin_models.dart' as admin;
import '../../features/admin/ui/admin_shell.dart';
import '../../features/fixture/routes/fixture_routes.dart';
import '../../features/matches/presentation/match_routes.dart';
import '../../features/registration/presentation/my_registrations_page.dart';
import '../../features/registration/presentation/registration_wizard_page.dart';
import '../../features/registration/presentation/team_applications_page.dart';
import '../../features/search/presentation/search_page.dart';
import '../../features/standings/presentation/points_table_page.dart';
import '../../features/team/presentation/create_team_page.dart';
import '../../features/team/presentation/my_teams_page.dart';
import '../../features/team/presentation/team_detail_page.dart';
import '../../features/team/presentation/team_edit_page.dart';
import '../../features/team/presentation/team_squad_page.dart';
import '../../features/auth/presentation/sign_in_page.dart';
import '../../features/auth/presentation/verify_code_page.dart';
import '../../features/auth/presentation/welcome_page.dart';
import '../../features/create/presentation/create_page.dart';
import '../../features/create/presentation/create_tournament_page.dart';
import '../../features/dev_tools/presentation/design_gallery_page.dart';
import '../../features/dev_tools/presentation/public_link_tester_page.dart';
import '../../features/dev_tools/presentation/role_tester_page.dart';
import '../../features/dev_tools/presentation/screen_map_page.dart';
import '../../features/dev_tools/presentation/sync_tester_page.dart';
import '../../features/explore/presentation/explore_page.dart';
import '../../features/home/presentation/home_page.dart';
import '../../features/my_sports/presentation/my_sports_page.dart';
import '../../features/my_sports/presentation/my_tournaments_page.dart';
import '../../features/navigation/presentation/no_access_page.dart';
import '../../features/navigation/presentation/not_found_page.dart';
import '../../features/navigation/presentation/planned_screen_page.dart';
import '../../features/profile/presentation/appearance_settings_page.dart';
import '../../features/profile/presentation/edit_profile_page.dart';
import '../../features/profile/presentation/language_settings_page.dart';
import '../../features/profile/presentation/privacy_settings_page.dart';
import '../../features/profile/presentation/profile_page.dart';
import '../../features/shell/presentation/main_shell.dart';
import '../../features/tournament/presentation/tournament_detail_page.dart';
import '../auth/account_role.dart';
import '../auth/app_user.dart';
import '../auth/current_user_provider.dart';
import '../config/env.dart';
import '../navigation/route_guard.dart';
import '../navigation/screen_registry.dart';
import 'app_routes.dart';
import '../l10n/app_strings.dart';

/// Tells the router to check access again when the signed-in person changes, so a
/// screen closes when someone signs out or loses a role.
class _RouterRefresh extends ChangeNotifier {
  void refresh() => notifyListeners();
}

/// Screens that have their own hand-written route. Every other screen in
/// `allScreens` gets a route (with its access check) generated below.
const Set<String> _handWrittenPaths = <String>{
  AppRoutes.home,
  AppRoutes.explore,
  AppRoutes.create,
  AppRoutes.mySports,
  AppRoutes.profile,
  AppRoutes.privacy,
  AppRoutes.language,
  AppRoutes.appearance,
  AppRoutes.signIn,
  AppRoutes.verify,
  AppRoutes.welcome,
  AppRoutes.editProfile,
  AppRoutes.noAccess,
  AppRoutes.createTournament,
  AppRoutes.myTournaments,
  AppRoutes.tournamentDetail,
  AppRoutes.createTeam,
  AppRoutes.myTeams,
  AppRoutes.myRegistrations,
  AppRoutes.tournamentRegister,
  AppRoutes.manageTeams,
  AppRoutes.teamDetail,
  AppRoutes.teamSquad,
  AppRoutes.teamEdit,
  '/search',
  '/admin',
  '/notifications',
  AppRoutes.myReports,
  AppRoutes.adminReports,
  AppRoutes.adminReviews,
};

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh();
  ref.listen<AppUser?>(currentUserProvider, (previous, next) => refresh.refresh());
  ref.onDispose(refresh.dispose);

  final generatedRoutes = <RouteBase>[
    for (final spec in allScreens)
      if (!_handWrittenPaths.contains(spec.path))
        GoRoute(
          path: spec.path,
          redirect: (context, state) => screenGuard(
            spec: spec,
            user: ref.read(currentUserProvider),
            params: state.pathParameters,
            location: state.uri.toString(),
          ),
          builder: (context, state) =>
              PlannedScreenPage(spec: spec, params: state.pathParameters),
        ),
  ];

  // Access rules of the screens that have their own route below.
  final welcomeSpec = allScreens.firstWhere((spec) => spec.id == 'auth.welcome');
  final editProfileSpec = allScreens.firstWhere((spec) => spec.id == 'settings.edit');
  final createTournamentSpec =
      allScreens.firstWhere((spec) => spec.id == 'create.tournament');
  final myTournamentsSpec =
      allScreens.firstWhere((spec) => spec.id == 'mine.tournaments');

  return GoRouter(
    initialLocation: AppRoutes.home,
    refreshListenable: refresh,
    // A person who signed in but has not given a name yet is sent to finish the
    // profile first. Sign-in screens and developer tools stay open.
    redirect: (context, state) {
      final user = ref.read(currentUserProvider);
      if (user == null || user.hasProfile || user.isSuspended) {
        return null;
      }
      final path = state.uri.path;
      final open = path == AppRoutes.welcome ||
          path == AppRoutes.noAccess ||
          path.startsWith(AppRoutes.signIn) ||
          path.startsWith('/dev');
      if (open) {
        return null;
      }
      return '${AppRoutes.welcome}?from=${Uri.encodeComponent(state.uri.toString())}';
    },
    errorBuilder: (context, state) => const NotFoundPage(),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MainShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const HomePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.explore,
                builder: (context, state) => const ExplorePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.create,
                builder: (context, state) => const CreatePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.mySports,
                builder: (context, state) => const MySportsPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                builder: (context, state) => const ProfilePage(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.signIn,
        builder: (context, state) =>
            SignInPage(from: state.uri.queryParameters['from']),
      ),
      GoRoute(
        path: AppRoutes.verify,
        builder: (context, state) => VerifyCodePage(
          phone: state.uri.queryParameters['phone'],
          from: state.uri.queryParameters['from'],
        ),
      ),
      GoRoute(
        path: AppRoutes.welcome,
        redirect: (context, state) => screenGuard(
          spec: welcomeSpec,
          user: ref.read(currentUserProvider),
          params: state.pathParameters,
          location: state.uri.toString(),
        ),
        builder: (context, state) =>
            WelcomePage(from: state.uri.queryParameters['from']),
      ),
      GoRoute(
        path: AppRoutes.editProfile,
        redirect: (context, state) => screenGuard(
          spec: editProfileSpec,
          user: ref.read(currentUserProvider),
          params: state.pathParameters,
          location: state.uri.toString(),
        ),
        builder: (context, state) => const EditProfilePage(),
      ),
      GoRoute(
        path: AppRoutes.noAccess,
        builder: (context, state) => const NoAccessPage(),
      ),
      GoRoute(
        path: AppRoutes.privacy,
        builder: (context, state) => const PrivacySettingsPage(),
      ),
      GoRoute(
        path: AppRoutes.language,
        builder: (context, state) => const LanguageSettingsPage(),
      ),
      GoRoute(
        path: AppRoutes.appearance,
        builder: (context, state) => const AppearanceSettingsPage(),
      ),
      GoRoute(
        path: AppRoutes.createTournament,
        redirect: (context, state) => screenGuard(
          spec: createTournamentSpec,
          user: ref.read(currentUserProvider),
          params: state.pathParameters,
          location: state.uri.toString(),
        ),
        builder: (context, state) => const CreateTournamentPage(),
      ),
      GoRoute(
        path: AppRoutes.myTournaments,
        redirect: (context, state) => screenGuard(
          spec: myTournamentsSpec,
          user: ref.read(currentUserProvider),
          params: state.pathParameters,
          location: state.uri.toString(),
        ),
        builder: (context, state) => const MyTournamentsPage(),
      ),
      GoRoute(
        path: AppRoutes.tournamentDetail,
        builder: (context, state) =>
            TournamentDetailPage(id: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: AppRoutes.createTeam,
        redirect: (context, state) => screenGuard(
          spec: allScreens.firstWhere((s) => s.id == 'create.team'),
          user: ref.read(currentUserProvider),
          params: state.pathParameters,
          location: state.uri.toString(),
        ),
        builder: (context, state) => const CreateTeamPage(),
      ),
      GoRoute(
        path: AppRoutes.myTeams,
        redirect: (context, state) => screenGuard(
          spec: allScreens.firstWhere((s) => s.id == 'mine.teams'),
          user: ref.read(currentUserProvider),
          params: state.pathParameters,
          location: state.uri.toString(),
        ),
        builder: (context, state) => const MyTeamsPage(),
      ),
      GoRoute(
        path: AppRoutes.myRegistrations,
        redirect: (context, state) => screenGuard(
          spec: allScreens.firstWhere((s) => s.id == 'mine.registrations'),
          user: ref.read(currentUserProvider),
          params: state.pathParameters,
          location: state.uri.toString(),
        ),
        builder: (context, state) => const MyRegistrationsPage(),
      ),
      GoRoute(
        path: AppRoutes.tournamentRegister,
        redirect: (context, state) => screenGuard(
          spec: allScreens.firstWhere((s) => s.id == 'tournament.register'),
          user: ref.read(currentUserProvider),
          params: state.pathParameters,
          location: state.uri.toString(),
        ),
        builder: (context, state) => RegistrationWizardPage(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.manageTeams,
        redirect: (context, state) => screenGuard(
          spec: allScreens.firstWhere((s) => s.id == 'manage.teams'),
          user: ref.read(currentUserProvider),
          params: state.pathParameters,
          location: state.uri.toString(),
        ),
        builder: (context, state) => TeamApplicationsPage(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.teamDetail,
        builder: (context, state) =>
            TeamDetailPage(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.teamSquad,
        redirect: (context, state) => screenGuard(
          spec: allScreens.firstWhere((s) => s.id == 'team.squad'),
          user: ref.read(currentUserProvider),
          params: state.pathParameters,
          location: state.uri.toString(),
        ),
        builder: (context, state) => TeamSquadPage(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: AppRoutes.teamEdit,
        redirect: (context, state) => screenGuard(
          spec: allScreens.firstWhere((s) => s.id == 'team.edit'),
          user: ref.read(currentUserProvider),
          params: state.pathParameters,
          location: state.uri.toString(),
        ),
        builder: (context, state) => TeamEditPage(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/search',
        builder: (context, state) => SearchPage(
          onOpenTournament: (item) =>
              context.push(AppRoutes.tournamentPath(item.id)),
          onOpenTeam: (item) => context.push(AppRoutes.teamDetailPath(item.id)),
        ),
      ),
      // Step 1.14: admin panel. Demo data until the backend is connected.
      GoRoute(
        path: '/admin',
        redirect: (context, state) => screenGuard(
          spec: allScreens.firstWhere((s) => s.id == 'admin.home'),
          user: ref.read(currentUserProvider),
          params: state.pathParameters,
          location: state.uri.toString(),
        ),
        builder: (context, state) => AdminPanelEntry(
          repository: DemoSeed.repository(),
          session: _adminSession(ref.read(currentUserProvider)),
          onLoginRequired: () => context.go(AppRoutes.signIn),
          onLogout: () => context.go(AppRoutes.home),
        ),
      ),
      // Step 1.8 fixture and Step 1.9 match screens bring their own paths.
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationsRoutePage(),
      ),
      GoRoute(
        path: '/tournaments/:id/bracket',
        builder: (context, state) =>
            KnockoutPublicRoutePage(tournamentId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/tournaments/:id/bracket/manage',
        builder: (context, state) =>
            KnockoutOrganizerRoutePage(tournamentId: state.pathParameters['id']!),
      ),
      // Step 1.15 safety screens call Supabase, so they need the backend.
      GoRoute(
        path: AppRoutes.myReports,
        builder: (context, state) => Env.isSupabaseConfigured
            ? const MyReportsPage()
            : ServiceNotConnectedPage(title: context.s.svNotConnectedTitle),
      ),
      GoRoute(
        path: AppRoutes.adminReports,
        redirect: (context, state) => screenGuard(
          spec: allScreens.firstWhere((s) => s.id == 'admin.home'),
          user: ref.read(currentUserProvider),
          params: state.pathParameters,
          location: state.uri.toString(),
        ),
        builder: (context, state) => Env.isSupabaseConfigured
            ? const AdminReportsPage()
            : ServiceNotConnectedPage(title: context.s.svNotConnectedTitle),
      ),
      GoRoute(
        path: AppRoutes.adminReviews,
        redirect: (context, state) => screenGuard(
          spec: allScreens.firstWhere((s) => s.id == 'admin.home'),
          user: ref.read(currentUserProvider),
          params: state.pathParameters,
          location: state.uri.toString(),
        ),
        builder: (context, state) => Env.isSupabaseConfigured
            ? const AdminReviewsPage()
            : ServiceNotConnectedPage(title: context.s.svNotConnectedTitle),
      ),
      GoRoute(
        path: '/tournaments/:id/points',
        builder: (context, state) =>
            PointsTablePage(tournamentId: state.pathParameters['id']!),
      ),
      ...fixtureRoutes(),
      ...matchRoutes(),
      ...generatedRoutes,
      if (Env.devToolsEnabled) ...[
        GoRoute(
          path: AppRoutes.devCricketPoints,
          builder: (context, state) => const CricketPointsDemoPage(),
        ),
        GoRoute(
          path: AppRoutes.devRoles,
          builder: (context, state) => const RoleTesterPage(),
        ),
        GoRoute(
          path: AppRoutes.devSync,
          builder: (context, state) => const SyncTesterPage(),
        ),
        GoRoute(
          path: AppRoutes.devLinks,
          builder: (context, state) => const PublicLinkTesterPage(),
        ),
        GoRoute(
          path: AppRoutes.devScreens,
          builder: (context, state) => const ScreenMapPage(),
        ),
        GoRoute(
          path: AppRoutes.devDesign,
          builder: (context, state) => const DesignGalleryPage(),
        ),
      ],
    ],
  );
});

/// The Step 1.14 admin panel allows admins only; the data layer checks again.
admin.AdminSession? _adminSession(AppUser? user) {
  if (user == null) {
    return null;
  }
  return admin.AdminSession(
    userId: user.id,
    role: user.accountRole == AccountRole.member
        ? admin.AppRole.viewer
        : admin.AppRole.admin,
    isBlocked: user.isSuspended,
  );
}
