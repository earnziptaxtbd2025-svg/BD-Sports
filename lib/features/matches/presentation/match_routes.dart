import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../l10n/match_strings.dart';
import 'providers/match_providers.dart';
import 'widgets/match_widgets.dart';
import 'screens/match_details_screen.dart';
import 'screens/match_form_screen.dart';
import 'screens/match_list_screen.dart';
import 'screens/match_report_screen.dart';
import 'screens/match_result_screen.dart';

/// Spread into the app's existing GoRouter `routes:` list.
/// Rename paths here if they collide with existing route names.
List<GoRoute> matchRoutes() => [
      GoRoute(
        path: '/tournaments/:tid/matches',
        builder: (c, s) => MatchListScreen(tournamentId: s.pathParameters['tid']!),
      ),
      GoRoute(
        path: '/tournaments/:tid/matches/new',
        builder: (c, s) => MatchFormScreen(tournamentId: s.pathParameters['tid']!),
      ),
      GoRoute(
        path: '/matches/:id',
        builder: (c, s) => MatchDetailsScreen(matchId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/matches/:id/edit',
        builder: (c, s) => _EditLoader(matchId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/matches/:id/result',
        builder: (c, s) => MatchResultScreen(matchId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/matches/:id/report',
        builder: (c, s) => MatchReportScreen(matchId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/matches/:id/history',
        builder: (c, s) => MatchHistoryScreen(matchId: s.pathParameters['id']!),
      ),
    ];

class _EditLoader extends ConsumerWidget {
  const _EditLoader({required this.matchId});
  final String matchId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(matchDetailsProvider(matchId));
    return m.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, __) => Scaffold(
          appBar: AppBar(),
          body: ErrorRetry(
              message: context.ms('generic_error'),
              onRetry: () => ref.invalidate(matchDetailsProvider(matchId)))),
      data: (match) => match == null
          ? Scaffold(appBar: AppBar(), body: Center(child: Text(context.ms('not_found'))))
          : MatchFormScreen(tournamentId: match.tournamentId, matchId: matchId),
    );
  }
}
