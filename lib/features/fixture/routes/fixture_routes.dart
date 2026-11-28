import 'package:go_router/go_router.dart';

import '../presentation/screens/fixture_arrange_screen.dart';
import '../presentation/screens/fixture_configure_screen.dart';
import '../presentation/screens/fixture_dashboard_screen.dart';
import '../presentation/screens/fixture_generate_screen.dart';
import '../presentation/screens/fixture_preview_screen.dart';
import '../presentation/screens/fixture_tournament_list_screen.dart';
import '../presentation/screens/fixture_view_screen.dart';
import 'fixture_route_paths.dart';

export 'fixture_route_paths.dart';

/// Add to the app router:
/// `GoRouter(routes: [..., ...fixtureRoutes()])`
///
/// Access control lives in the wizard controller (organizer check through
/// `FixtureAccess`), and every screen renders a friendly "no permission" /
/// "not found" state, so deep links cannot open someone else's fixture.
List<RouteBase> fixtureRoutes() => <RouteBase>[
      GoRoute(
        name: FixtureScreenIds.select,
        path: FixturePaths.select,
        builder: (_, __) => const FixtureTournamentListScreen(),
      ),
      GoRoute(
        name: FixtureScreenIds.dashboard,
        path: FixturePaths.dashboardPattern,
        builder: (_, state) =>
            FixtureDashboardScreen(tournamentId: state.pathParameters['tournamentId'] ?? ''),
      ),
      GoRoute(
        name: FixtureScreenIds.generate,
        path: FixturePaths.generatePattern,
        builder: (_, state) =>
            FixtureGenerateScreen(tournamentId: state.pathParameters['tournamentId'] ?? ''),
      ),
      GoRoute(
        name: FixtureScreenIds.configure,
        path: FixturePaths.configurePattern,
        builder: (_, state) =>
            FixtureConfigureScreen(tournamentId: state.pathParameters['tournamentId'] ?? ''),
      ),
      GoRoute(
        name: FixtureScreenIds.arrange,
        path: FixturePaths.arrangePattern,
        builder: (_, state) => FixtureArrangeScreen(
          tournamentId: state.pathParameters['tournamentId'] ?? '',
          fromPreview: state.uri.queryParameters['from'] == 'preview',
        ),
      ),
      GoRoute(
        name: FixtureScreenIds.preview,
        path: FixturePaths.previewPattern,
        builder: (_, state) =>
            FixturePreviewScreen(tournamentId: state.pathParameters['tournamentId'] ?? ''),
      ),
      GoRoute(
        name: FixtureScreenIds.view,
        path: FixturePaths.viewPattern,
        builder: (_, state) => FixtureViewScreen(
          tournamentId: state.pathParameters['tournamentId'] ?? '',
          version: int.tryParse(state.uri.queryParameters['version'] ?? ''),
        ),
      ),
    ];
