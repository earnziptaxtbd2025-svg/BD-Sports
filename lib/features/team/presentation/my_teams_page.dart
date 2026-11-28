import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/team/registration_providers.dart';
import '../../../core/team/registration_repository.dart';
import '../../../core/team/registration_rules.dart';
import '../../../core/team/team_models.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/brand_app_bar.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/neon_button.dart';
import '../../../core/widgets/rule_issue_text.dart';
import '../../../core/widgets/team_card.dart';
import '../../../core/widgets/team_image.dart';

/// My saved teams.
class MyTeamsPage extends ConsumerWidget {
  const MyTeamsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(myTeamsProvider);
    return Scaffold(
      backgroundColor: context.palette.bgBase,
      appBar: BrandAppBar(title: s.trMyTeamsTitle),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: context.palette.accent,
        onPressed: () => context.push(AppRoutes.createTeam),
        icon: const Icon(Icons.add),
        label: Text(s.trCreateTeam),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: EmptyStateCard(icon: Icons.lock_outline, message: s.trSignInFirst),
        ),
        data: (teams) => RefreshIndicator(
          onRefresh: () => ref.read(myTeamsProvider.notifier).refresh(),
          child: teams.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [EmptyStateCard(icon: Icons.groups_outlined, message: s.trNoTeams)],
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenH,
                    AppSpacing.screenH,
                    AppSpacing.screenH,
                    88,
                  ),
                  itemCount: teams.length,
                  separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, i) => _Item(bundle: teams[i]),
                ),
        ),
      ),
    );
  }
}

class _Item extends ConsumerWidget {
  const _Item({required this.bundle});

  final TeamBundle bundle;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final s = context.s;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.palette.surface,
        title: Text(s.trDeleteTeam),
        content: Text(s.trDeleteTeamBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(s.trCancel)),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(s.trDeleteTeam)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(registrationRepositoryProvider).deleteTeam(bundle.team.id);
      ref.invalidate(myTeamsProvider);
    } on RegistrationException catch (e) {
      if (!context.mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(registrationErrorText(context, e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = bundle.team;
    String? captain;
    for (final p in bundle.players) {
      if (p.isCaptain) captain = p.fullName;
    }
    return TeamCard(
      name: t.name,
      leading: TeamImage(name: t.name, imageKey: TeamImageKeys.logo(t.id), path: t.logoPath),
      areaText: areaSummaryText(context, t.area),
      captainName: captain,
      playerCount: bundle.players.length,
      onTap: () => context.push(AppRoutes.teamDetailPath(t.id)),
      actions: [
        NeonButton(
          label: context.s.trDeleteTeam,
          icon: Icons.delete_outline,
          style: NeonButtonStyle.red,
          onPressed: () => _delete(context, ref),
        ),
      ],
    );
  }
}
