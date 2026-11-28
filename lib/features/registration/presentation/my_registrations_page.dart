import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/team/registration_models.dart';
import '../../../core/team/registration_providers.dart';
import '../../../core/team/team_models.dart';
import '../../../core/team/tournament_info_source.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/brand_app_bar.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/registration_status_badge.dart';
import '../../../core/widgets/rule_issue_text.dart';
import '../../../core/widgets/team_card.dart';
import '../../../core/widgets/team_image.dart';
import 'registration_detail_sheet.dart';

/// My registrations with their status.
class MyRegistrationsPage extends ConsumerWidget {
  const MyRegistrationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final async = ref.watch(myRegistrationsProvider);
    return Scaffold(
      backgroundColor: context.palette.bgBase,
      appBar: BrandAppBar(title: s.trOpenMyRegistrations),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: EmptyStateCard(icon: Icons.lock_outline, message: s.trSignInFirst),
        ),
        data: (list) => RefreshIndicator(
          onRefresh: () => ref.read(myRegistrationsProvider.notifier).refresh(),
          child: list.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    EmptyStateCard(icon: Icons.assignment_outlined, message: s.trNoRegistrations),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.screenH),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, i) => _Item(registration: list[i]),
                ),
        ),
      ),
    );
  }
}

class _Item extends ConsumerWidget {
  const _Item({required this.registration});

  final Registration registration;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = registration;
    final title = ref.watch(tournamentInfoProvider(r.tournamentId)).valueOrNull?.title;
    return TeamCard(
      name: r.teamName,
      leading: TeamImage(name: r.teamName, imageKey: TeamImageKeys.logo(r.teamId), path: r.logoPath),
      areaText: title != null && title.isNotEmpty ? title : areaSummaryText(context, r.area),
      captainName: r.captainName,
      playerCount: r.players.length,
      badge: RegistrationStatusBadge(
        status: r.status,
        syncState: r.syncState,
        syncReason: r.syncReason,
      ),
      onTap: () => showRegistrationDetailSheet(context, r),
    );
  }
}
