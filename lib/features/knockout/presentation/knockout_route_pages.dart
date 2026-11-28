import 'package:bsp_knockout_ui/bsp_knockout_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/env.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/service_not_connected_page.dart';

/// The connection to the Step 1.12 knockout server. Null when the build has no
/// KNOCKOUT_API_BASE, so the bracket screens say "not connected" instead of failing.
final knockoutApiProvider = Provider<KnockoutApi?>((ref) {
  if (Env.knockoutApiBase.isEmpty) {
    return null;
  }
  return KnockoutApi(
    baseUrl: Env.knockoutApiBase,
    getToken: () => Env.isSupabaseConfigured
        ? Supabase.instance.client.auth.currentSession?.accessToken
        : null,
  );
});

/// Public bracket of a tournament (anyone can read it).
class KnockoutPublicRoutePage extends ConsumerWidget {
  const KnockoutPublicRoutePage({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final api = ref.watch(knockoutApiProvider);
    if (api == null) {
      return ServiceNotConnectedPage(title: context.s.kbTitle);
    }
    return KnockoutPublicScreen(
      api: api,
      tournamentId: tournamentId,
      onOpenMatch: (match) => context.push('/matches/${match.id}'),
    );
  }
}

/// Organizer console: the server checks again who may do what.
class KnockoutOrganizerRoutePage extends ConsumerWidget {
  const KnockoutOrganizerRoutePage({super.key, required this.tournamentId});

  final String tournamentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final api = ref.watch(knockoutApiProvider);
    if (api == null) {
      return ServiceNotConnectedPage(title: context.s.kbManageTitle);
    }
    return KnockoutOrganizerScreen(
      api: api,
      tournamentId: tournamentId,
      onOpenMatch: (match) => context.push('/matches/${match.id}'),
    );
  }
}
