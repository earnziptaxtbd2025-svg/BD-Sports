import 'package:flutter/material.dart';

import '../l10n/admin_strings.dart';
import '../models/admin_models.dart';
import '../state/admin_controller.dart';
import 'report_log_pages.dart';
import 'tournament_pages.dart';
import 'widgets.dart';

enum AdminSection { dashboard, tournaments, users, organizers, reports, logs }

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.controller, required this.onNavigate});
  final AdminController controller;
  final ValueChanged<AdminSection> onNavigate;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        switch (controller.dashStatus) {
          case LoadStatus.loading:
            return const Center(child: CircularProgressIndicator());
          case LoadStatus.error:
            return StateMessage(
              icon: Icons.error_outline,
              text: s(controller.dashError?.messageKey ?? 'err_server'),
              actionLabel: s('retry'),
              onAction: controller.loadDashboard,
            );
          case LoadStatus.empty:
            return StateMessage(icon: Icons.dashboard_outlined, text: s('dash_empty'), actionLabel: s('refresh'), onAction: controller.loadDashboard);
          case LoadStatus.data:
            return _content(context, controller.dashboard!);
        }
      },
    );
  }

  Widget _content(BuildContext context, DashboardData d) {
    final s = S.of(context);
    final cards = <_Stat>[
      _Stat(s('st_users'), d.totalUsers, Icons.people_outline, Colors.blue, AdminSection.users),
      _Stat(s('st_organizers'), d.totalOrganizers, Icons.badge_outlined, Colors.indigo, AdminSection.organizers),
      _Stat(s('st_tournaments'), d.totalTournaments, Icons.emoji_events_outlined, Colors.teal, AdminSection.tournaments),
      _Stat(s('st_pending_t'), d.pendingTournaments, Icons.hourglass_top, Colors.orange, AdminSection.tournaments),
      _Stat(s('st_published_t'), d.publishedTournaments, Icons.check_circle_outline, Colors.green, AdminSection.tournaments),
      _Stat(s('st_rejected_t'), d.rejectedTournaments, Icons.cancel_outlined, Colors.red, AdminSection.tournaments),
      _Stat(s('st_blocked_users'), d.blockedUsers, Icons.person_off_outlined, Colors.red, AdminSection.users),
      _Stat(s('st_blocked_orgs'), d.blockedOrganizers, Icons.block, Colors.deepOrange, AdminSection.organizers),
      _Stat(s('st_reports'), d.totalReports, Icons.flag_outlined, Colors.purple, AdminSection.reports),
      _Stat(s('st_pending_r'), d.pendingReports, Icons.outlined_flag, Colors.orange, AdminSection.reports),
    ];
    return RefreshIndicator(
      onRefresh: controller.refreshAll,
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth - 32;
        final cols = w >= 1000 ? 5 : (w >= 640 ? 3 : 2);
        final cardW = (w - 12 * (cols - 1)) / cols;
        final panelW = w >= 900 ? (w - 12) / 2 : w;
        return ListView(padding: const EdgeInsets.all(16), children: [
          if (controller.repo.isDemo)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.amber.shade100, borderRadius: BorderRadius.circular(10)),
              child: Row(children: [const Icon(Icons.info_outline, size: 18), const SizedBox(width: 8), Expanded(child: Text(s('demo_banner')))]),
            ),
          SectionTitle(s('quick_actions')),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.icon(icon: const Icon(Icons.hourglass_top), label: Text(s('qa_pending')), onPressed: () => onNavigate(AdminSection.tournaments)),
            OutlinedButton.icon(icon: const Icon(Icons.fact_check_outlined), label: Text(s('nav_tournaments')), onPressed: () => onNavigate(AdminSection.tournaments)),
            OutlinedButton.icon(icon: const Icon(Icons.people_outline), label: Text(s('nav_users')), onPressed: () => onNavigate(AdminSection.users)),
            OutlinedButton.icon(icon: const Icon(Icons.badge_outlined), label: Text(s('nav_organizers')), onPressed: () => onNavigate(AdminSection.organizers)),
            OutlinedButton.icon(icon: const Icon(Icons.flag_outlined), label: Text(s('nav_reports')), onPressed: () => onNavigate(AdminSection.reports)),
          ]),
          SectionTitle(s('overview')),
          Wrap(spacing: 12, runSpacing: 12, children: [for (final c in cards) SizedBox(width: cardW, child: _StatCard(c, onNavigate))]),
          const SizedBox(height: 8),
          Wrap(spacing: 12, runSpacing: 12, children: [
            SizedBox(width: panelW, child: _Panel(
              title: s('pending_list'),
              actionLabel: s('view_all'),
              onAction: () => onNavigate(AdminSection.tournaments),
              children: [
                for (final t in d.pendingList)
                  ListTile(dense: true, title: Text(t.name), subtitle: Text('${t.organizerName} · ${fmtDate(t.submittedAt)}'), trailing: const Icon(Icons.chevron_right), onTap: () => openTournamentDetail(context, controller, t.id)),
              ],
            )),
            SizedBox(width: panelW, child: _Panel(
              title: s('recent_users'),
              actionLabel: s('view_all'),
              onAction: () => onNavigate(AdminSection.users),
              children: [for (final u in d.recentUsers) ListTile(dense: true, leading: Avatar(name: u.name, url: u.avatarUrl, radius: 14), title: Text(u.name), subtitle: Text('${s('role_${u.role.name}')} · ${fmtDate(u.createdAt)}'))],
            )),
            SizedBox(width: panelW, child: _Panel(
              title: s('recent_organizers'),
              actionLabel: s('view_all'),
              onAction: () => onNavigate(AdminSection.organizers),
              children: [for (final o in d.recentOrganizers) ListTile(dense: true, leading: Avatar(name: o.name, url: o.logoUrl, radius: 14), title: Text(o.orgName ?? o.name), subtitle: Text('${o.location} · ${fmtDate(o.createdAt)}'))],
            )),
            SizedBox(width: panelW, child: _Panel(
              title: s('recent_reports'),
              actionLabel: s('view_all'),
              onAction: () => onNavigate(AdminSection.reports),
              children: [for (final r in d.recentReports) ListTile(dense: true, title: Text('${r.id} · ${r.reportedEntityName}'), subtitle: Text('${s('rt_${r.type.name}')} · ${fmtDate(r.submittedAt)}'), trailing: reportBadge(s, r.status), onTap: () => openReportDetail(context, controller, r.id))],
            )),
          ]),
        ]);
      }),
    );
  }
}

class _Stat {
  const _Stat(this.label, this.value, this.icon, this.color, this.target);
  final String label;
  final int value;
  final IconData icon;
  final Color color;
  final AdminSection target;
}

class _StatCard extends StatelessWidget {
  const _StatCard(this.stat, this.onNavigate);
  final _Stat stat;
  final ValueChanged<AdminSection> onNavigate;
  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => onNavigate(stat.target),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(stat.icon, color: stat.color),
              const SizedBox(height: 8),
              Text('${stat.value}', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              Text(stat.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
        ),
      );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.title, required this.children, required this.actionLabel, required this.onAction});
  final String title;
  final List<Widget> children;
  final String actionLabel;
  final VoidCallback onAction;
  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Expanded(child: Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
              TextButton(onPressed: onAction, child: Text(actionLabel)),
            ]),
          ),
          if (children.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(s('empty'))) else ...children,
        ]),
      ),
    );
  }
}
