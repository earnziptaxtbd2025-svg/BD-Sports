import 'package:flutter/material.dart';

import '../l10n/admin_strings.dart';
import '../models/admin_models.dart';
import '../state/admin_controller.dart';
import 'tournament_pages.dart';
import 'widgets.dart';

String _short(String t) => t.length > 60 ? '${t.substring(0, 60)}…' : t;

/// READ-ONLY: view, search, filter and read existing report data.
/// (No submission / moderation here: that belongs to Step 1.15.)
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key, required this.controller});
  final AdminController controller;
  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  @override
  void initState() {
    super.initState();
    widget.controller.reports.ensureLoaded();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final c = widget.controller;
    final pc = c.reports;
    return Column(children: [
      Toolbar(children: [
        SizedBox(width: 300, child: SearchBox(hint: s('search_report'), initial: pc.search, onChanged: pc.setSearch)),
        DropFilter(
          label: s('c_type'),
          options: {'all': s('f_all'), 'tournament': s('rt_tournament'), 'user': s('rt_user')},
          selected: pc.filters['type'] ?? 'all',
          onSelected: (v) => pc.setFilter('type', v),
        ),
        DropFilter(
          label: s('c_status'),
          options: {'all': s('f_all'), for (final r in ReportStatus.values) r.name: s('rs_${r.name}')},
          selected: pc.filters['status'] ?? 'all',
          onSelected: (v) => pc.setFilter('status', v),
        ),
        DropFilter(
          label: s('c_date'),
          options: {'all': s('f_all'), '7': s('last_7'), '30': s('last_30')},
          selected: pc.filters['period'] ?? 'all',
          onSelected: (v) => pc.setFilter('period', v),
        ),
      ]),
      Expanded(
        child: PagedView<Report>(
          controller: pc,
          columns: [s('c_id'), s('c_type'), s('c_reported'), s('c_reporter'), s('c_date'), s('c_status'), s('c_desc'), s('c_actions')],
          cells: (r) => [
            Text(r.id),
            Text(s('rt_${r.type.name}')),
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 180), child: Text(r.reportedEntityName, overflow: TextOverflow.ellipsis)),
            Text(r.reporterName),
            Text(fmtDate(r.submittedAt)),
            reportBadge(s, r.status),
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 220), child: Text(_short(r.description), overflow: TextOverflow.ellipsis)),
            IconButton(tooltip: s('view'), icon: const Icon(Icons.visibility_outlined), onPressed: () => openReportDetail(context, c, r.id)),
          ],
          card: (r) => Card(
            child: InkWell(
              onTap: () => openReportDetail(context, c, r.id),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [Expanded(child: Text('${r.id} · ${s('rt_${r.type.name}')}', style: const TextStyle(fontWeight: FontWeight.w700))), reportBadge(s, r.status)]),
                  const SizedBox(height: 6),
                  Text('${s('c_reported')}: ${r.reportedEntityName}'),
                  Text('${s('c_reporter')}: ${r.reporterName} · ${fmtDate(r.submittedAt)}'),
                  Text(_short(r.description)),
                ]),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

void openReportDetail(BuildContext context, AdminController c, String id) {
  final s = S.of(context);
  showDetailDialog(context, title: s('r_details'), child: DetailLoader<ReportDetail>(
    load: () => c.repo.reportDetail(c.session, id),
    builder: (ctx, d, _) {
      final r = d.report;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: Text(r.id, style: Theme.of(ctx).textTheme.titleLarge)), reportBadge(s, r.status)]),
        InfoRow(s('c_type'), s('rt_${r.type.name}')),
        InfoRow(s('c_date'), fmtDateTime(r.submittedAt)),
        SectionTitle(s('reporter')),
        InfoRow(s('c_user'), '${r.reporterName} (${r.reporterId})'),
        InfoRow(s('c_phone'), c.session.contact(r.reporterPhone)),
        SectionTitle(s('c_reported')),
        InfoRow(s('c_user'), '${r.reportedEntityName} (${r.reportedEntityId})'),
        SectionTitle(s('c_desc')),
        Text(r.description),
        SectionTitle(s('related_entity')),
        if (d.tournament == null && d.user == null) Text(s('related_missing')),
        if (d.tournament != null) ...[
          InfoRow(s('c_tournament'), d.tournament!.name),
          InfoRow(s('c_organizer'), d.tournament!.organizerName),
          InfoRow(s('c_status'), s('ts_${d.tournament!.status.name}')),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () {
              Navigator.pop(ctx);
              openTournamentDetail(context, c, d.tournament!.id);
            },
            child: Text(s('open_tournament')),
          ),
        ],
        if (d.user != null) ...[
          InfoRow(s('c_user'), d.user!.name),
          InfoRow(s('c_role'), s('role_${d.user!.role.name}')),
          InfoRow(s('c_status'), s('acct_${d.user!.status.name}')),
        ],
      ]);
    },
  ));
}

class ActionHistoryPage extends StatefulWidget {
  const ActionHistoryPage({super.key, required this.controller});
  final AdminController controller;
  @override
  State<ActionHistoryPage> createState() => _ActionHistoryPageState();
}

class _ActionHistoryPageState extends State<ActionHistoryPage> {
  @override
  void initState() {
    super.initState();
    widget.controller.logs.ensureLoaded();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final pc = widget.controller.logs;
    String change(AdminActionLog l) => '${localizeStatus(s, l.previousStatus)} → ${localizeStatus(s, l.newStatus)}';
    return Column(children: [
      Toolbar(children: [
        SizedBox(width: 300, child: SearchBox(hint: s('search_log'), initial: pc.search, onChanged: pc.setSearch)),
        DropFilter(
          label: s('c_action'),
          options: {'all': s('f_all'), for (final a in AdminActionType.values) a.name: s('act_${a.name}')},
          selected: pc.filters['action'] ?? 'all',
          onSelected: (v) => pc.setFilter('action', v),
        ),
      ]),
      Expanded(
        child: PagedView<AdminActionLog>(
          controller: pc,
          columns: [s('c_time'), s('c_admin'), s('c_action'), s('c_target'), s('c_change'), s('reason')],
          cells: (l) => [
            Text(fmtDateTime(l.createdAt)),
            Text('${l.adminName} (${l.adminId})'),
            Text(s('act_${l.actionType.name}')),
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 220), child: Text('${s('tgt_${l.targetType}')}: ${l.targetName} (${l.targetId})', overflow: TextOverflow.ellipsis)),
            Text(change(l)),
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 220), child: Text(l.reason ?? '—', overflow: TextOverflow.ellipsis)),
          ],
          card: (l) => Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s('act_${l.actionType.name}'), style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('${s('tgt_${l.targetType}')}: ${l.targetName} (${l.targetId})'),
                Text(change(l)),
                Text('${l.adminName} · ${fmtDateTime(l.createdAt)}'),
                if (l.reason != null) Text('${s('reason')}: ${l.reason}'),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }
}
