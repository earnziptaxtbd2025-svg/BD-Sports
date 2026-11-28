import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/team/registration_models.dart';
import '../../../core/team/registration_providers.dart';
import '../../../core/team/registration_repository.dart';
import '../../../core/team/registration_rules.dart';
import '../../../core/team/tournament_info_source.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/brand_app_bar.dart';
import '../../../core/widgets/empty_state_card.dart';
import '../../../core/widgets/neon_tab_bar.dart';
import '../../../core/widgets/neon_text_field.dart';
import '../../../core/widgets/rule_issue_text.dart';
import '../../../core/widgets/slots_counter.dart';
import '../../../core/widgets/tournament_status_badge.dart';
import 'application_card.dart';
import 'registration_detail_sheet.dart';
import 'reject_dialog.dart';

/// Team applications of a tournament, for the organizer.
class TeamApplicationsPage extends ConsumerStatefulWidget {
  const TeamApplicationsPage({super.key, required this.id});

  final String id;

  @override
  ConsumerState<TeamApplicationsPage> createState() => _ApplicationsState();
}

class _ApplicationsState extends ConsumerState<TeamApplicationsPage> {
  final TextEditingController _search = TextEditingController();
  int _tab = 0;
  String? _busyId;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  static const _order = [
    RegistrationStatus.pending,
    RegistrationStatus.approved,
    RegistrationStatus.waitlisted,
    RegistrationStatus.rejected,
  ];

  Future<void> _decide(Registration r, RegistrationDecision d) async {
    if (_busyId != null) return;
    String? reason;
    if (d == RegistrationDecision.reject) {
      reason = await showRejectDialog(context);
      if (reason == null || !mounted) return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final s = context.s;
    setState(() => _busyId = r.id);
    try {
      await ref.read(registrationRepositoryProvider).decide(r.id, d, reason: reason);
      ref.invalidate(applicationsProvider(widget.id));
      ref.invalidate(approvedTeamsProvider(widget.id));
      messenger.showSnackBar(SnackBar(content: Text(s.trDecisionSaved)));
    } on RegistrationException catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(registrationErrorText(context, e))));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final t = context.appText;
    final allowed = ref.watch(canManageRegistrationsProvider(widget.id));
    final info = ref.watch(tournamentInfoProvider(widget.id)).valueOrNull;
    final async = ref.watch(applicationsProvider(widget.id));
    Widget message(String text, IconData icon) => Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: EmptyStateCard(icon: icon, message: text),
        );
    return Scaffold(
      backgroundColor: p.bgBase,
      appBar: BrandAppBar(title: s.trApplicationsTitle),
      body: !allowed
          ? message(s.trDenied, Icons.lock_outline)
          : async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => message(s.trDenied, Icons.lock_outline),
              data: (all) {
                final counts = RegistrationRules.counts(all);
                final limit = info?.teamLimit;
                final free = RegistrationRules.hasFreePlace(counts.approved, limit);
                final needle = _search.text.trim().toLowerCase();
                final shown = [
                  for (final r in all)
                    if (r.status == _order[_tab] &&
                        (needle.isEmpty ||
                            r.teamName.toLowerCase().contains(needle) ||
                            r.captainName.toLowerCase().contains(needle)))
                      r,
                ];
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.screenH),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(child: SlotsCounter(approved: counts.approved, limit: limit)),
                              if (info != null) ...[
                                const SizedBox(width: AppSpacing.sm),
                                TournamentStatusBadge(status: info.status),
                              ],
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          NeonTextField(
                            label: s.trSearchTeams,
                            controller: _search,
                            prefixIcon: Icons.search,
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          NeonTabBar(
                            selectedIndex: _tab,
                            onChanged: (i) => setState(() => _tab = i),
                            tabs: [
                              NeonTab(label: '${s.trTabPending} (${counts.pending})'),
                              NeonTab(label: '${s.trTabApproved} (${counts.approved})'),
                              NeonTab(label: '${s.trTabWaiting} (${counts.waitlisted})'),
                              NeonTab(label: '${s.trTabRejected} (${counts.rejected})'),
                            ],
                          ),
                          if (!free && counts.pending > 0)
                            Padding(
                              padding: const EdgeInsets.only(top: AppSpacing.sm),
                              child: Text(s.trNoSlot, style: t.caption.copyWith(color: p.orangeText)),
                            ),
                          if (free && counts.waitlisted > 0)
                            Padding(
                              padding: const EdgeInsets.only(top: AppSpacing.sm),
                              child: Text(s.trSlotFreeHint, style: t.caption.copyWith(color: p.accent)),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: () => ref.read(applicationsProvider(widget.id).notifier).refresh(),
                        child: shown.isEmpty
                            ? ListView(
                                padding: const EdgeInsets.all(AppSpacing.lg),
                                children: [
                                  EmptyStateCard(
                                    icon: Icons.groups_outlined,
                                    message: switch (_tab) {
                                      0 => s.trNoPending,
                                      1 => s.trNoApproved,
                                      2 => s.trNoWaiting,
                                      _ => s.trNoRejected,
                                    },
                                  ),
                                ],
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.screenH,
                                  0,
                                  AppSpacing.screenH,
                                  AppSpacing.xl,
                                ),
                                itemCount: shown.length,
                                separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
                                itemBuilder: (context, i) => ApplicationCard(
                                  registration: shown[i],
                                  hasFreePlace: free,
                                  busy: _busyId == shown[i].id,
                                  onView: () => showRegistrationDetailSheet(
                                    context,
                                    shown[i],
                                    organizerView: true,
                                  ),
                                  onDecide: (d) => _decide(shown[i], d),
                                ),
                              ),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}
