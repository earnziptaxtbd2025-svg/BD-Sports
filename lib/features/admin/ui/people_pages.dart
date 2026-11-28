import 'package:flutter/material.dart';

import '../l10n/admin_strings.dart';
import '../models/admin_models.dart';
import '../state/admin_controller.dart';
import 'tournament_pages.dart';
import 'widgets.dart';

Map<String, String> _acctFilters(S s) =>
    {'all': s('f_all'), 'active': s('f_active'), 'blocked': s('f_blocked'), 'recent': s('f_recent')};

Map<String, String> _locationOptions(S s, List<String> locs) => {'all': s('f_all_locations'), for (final l in locs) l: l};

/// Confirm -> block/unblock -> message. Reason is optional for blocks.
Future<bool> blockFlow(BuildContext context, AdminController c,
    {required bool organizer, required String id, required String name, required bool block}) async {
  final s = S.of(context);
  final title = organizer ? (block ? s('q_block_o') : s('q_unblock_o')) : (block ? s('q_block_u') : s('q_unblock_u'));
  final r = await showConfirm(context,
      title: title,
      message: '$name\nID: $id',
      confirmLabel: block ? s('block') : s('unblock'),
      destructive: block,
      askReason: block,
      reasonLabel: s('reason_optional'));
  if (r == null) return false;
  final err = organizer
      ? await c.setOrganizerBlocked(id, block, r.reason)
      : await c.setUserBlocked(id, block, r.reason);
  if (!context.mounted) return err == null;
  if (err == null) {
    showSnack(context, block ? s('ok_blocked') : s('ok_unblocked'));
  } else {
    showSnack(context, errorText(s, err), error: true);
  }
  return err == null;
}

class UsersPage extends StatefulWidget {
  const UsersPage({super.key, required this.controller});
  final AdminController controller;
  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  @override
  void initState() {
    super.initState();
    widget.controller.users.ensureLoaded();
    widget.controller.loadLocations();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final c = widget.controller;
    final pc = c.users;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) => Column(children: [
        Toolbar(children: [
          SizedBox(width: 300, child: SearchBox(hint: s('search_user'), initial: pc.search, onChanged: pc.setSearch)),
          ChipFilter(options: _acctFilters(s), selected: pc.filters['filter'] ?? 'all', onSelected: (v) => pc.setFilter('filter', v)),
          DropFilter(
            label: s('c_role'),
            options: {'all': s('f_all_roles'), for (final r in AppRole.values) r.name: s('role_${r.name}')},
            selected: pc.filters['role'] ?? 'all',
            onSelected: (v) => pc.setFilter('role', v),
          ),
          DropFilter(label: s('c_location'), options: _locationOptions(s, c.locations), selected: pc.filters['location'] ?? 'all', onSelected: (v) => pc.setFilter('location', v)),
        ]),
        Expanded(
          child: PagedView<AdminUser>(
            controller: pc,
            columns: [s('c_user'), s('c_phone'), s('c_id'), s('c_location'), s('c_created'), s('c_role'), s('c_status'), s('c_actions')],
            cells: (u) => [
              Row(mainAxisSize: MainAxisSize.min, children: [Avatar(name: u.name, url: u.avatarUrl, radius: 14), const SizedBox(width: 8), Text(u.name)]),
              Text(c.session.contact(u.phone)),
              Text(u.id),
              Text(u.location),
              Text(fmtDate(u.createdAt)),
              Text(s('role_${u.role.name}')),
              accountBadge(s, u.status),
              _actions(context, u),
            ],
            card: (u) => Card(
              child: InkWell(
                onTap: () => _openDetail(context, u.id),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Avatar(name: u.name, url: u.avatarUrl), const SizedBox(width: 10), Expanded(child: Text(u.name, style: const TextStyle(fontWeight: FontWeight.w700))), accountBadge(s, u.status)]),
                    const SizedBox(height: 6),
                    Text('${u.id} · ${s('role_${u.role.name}')}'),
                    Text('${c.session.contact(u.phone)} · ${u.location}'),
                    Text('${s('c_created')}: ${fmtDate(u.createdAt)}'),
                    Align(alignment: Alignment.centerRight, child: _actions(context, u)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _actions(BuildContext context, AdminUser u) {
    final s = S.of(context);
    final c = widget.controller;
    final blocked = u.status == AccountStatus.blocked;
    final busy = c.isBusy('u:${u.id}');
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(tooltip: s('view'), icon: const Icon(Icons.visibility_outlined), onPressed: () => _openDetail(context, u.id)),
      IconButton(
        tooltip: blocked ? s('unblock') : s('block'),
        icon: Icon(blocked ? Icons.lock_open : Icons.block, color: blocked ? Colors.green : Colors.red),
        onPressed: busy ? null : () => blockFlow(context, c, organizer: false, id: u.id, name: u.name, block: !blocked),
      ),
    ]);
  }

  void _openDetail(BuildContext context, String id) {
    final s = S.of(context);
    final c = widget.controller;
    showDetailDialog(context, title: s('u_details'), child: DetailLoader<UserDetail>(
      load: () => c.repo.userDetail(c.session, id),
      builder: (ctx, d, reload) {
        final u = d.user;
        final blocked = u.status == AccountStatus.blocked;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Avatar(name: u.name, url: u.avatarUrl, radius: 26), const SizedBox(width: 12), Expanded(child: Text(u.name, style: Theme.of(ctx).textTheme.titleLarge)), accountBadge(s, u.status)]),
          const SizedBox(height: 8),
          InfoRow(s('c_id'), u.id),
          InfoRow(s('c_phone'), c.session.contact(u.phone)),
          InfoRow(s('c_role'), s('role_${u.role.name}')),
          InfoRow(s('c_location'), u.location),
          InfoRow(s('c_created'), fmtDateTime(u.createdAt)),
          SectionTitle(s('organizer_rel')),
          Text(d.organizer == null ? s('none') : '${d.organizer!.name} (${d.organizer!.id}) · ${s('acct_${d.organizer!.status.name}')}'),
          SectionTitle(s('created_tournaments')),
          if (d.createdTournaments.isEmpty) Text(s('none')),
          for (final t in d.createdTournaments) ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(t.name), trailing: tournamentBadge(s, t.status)),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: blocked ? null : FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            icon: Icon(blocked ? Icons.lock_open : Icons.block),
            label: Text(blocked ? s('unblock') : s('block')),
            onPressed: () async {
              final ok = await blockFlow(ctx, c, organizer: false, id: u.id, name: u.name, block: !blocked);
              if (ok && ctx.mounted) reload();
            },
          ),
        ]);
      },
    ));
  }
}

class OrganizersPage extends StatefulWidget {
  const OrganizersPage({super.key, required this.controller});
  final AdminController controller;
  @override
  State<OrganizersPage> createState() => _OrganizersPageState();
}

class _OrganizersPageState extends State<OrganizersPage> {
  @override
  void initState() {
    super.initState();
    widget.controller.organizers.ensureLoaded();
    widget.controller.loadLocations();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final c = widget.controller;
    final pc = c.organizers;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) => Column(children: [
        Toolbar(children: [
          SizedBox(width: 300, child: SearchBox(hint: s('search_organizer'), initial: pc.search, onChanged: pc.setSearch)),
          ChipFilter(options: _acctFilters(s), selected: pc.filters['filter'] ?? 'all', onSelected: (v) => pc.setFilter('filter', v)),
          DropFilter(label: s('c_location'), options: _locationOptions(s, c.locations), selected: pc.filters['location'] ?? 'all', onSelected: (v) => pc.setFilter('location', v)),
        ]),
        Expanded(
          child: PagedView<Organizer>(
            controller: pc,
            columns: [s('c_organizer'), s('c_id'), s('c_contact'), s('c_location'), s('c_created'), s('c_tournaments'), s('c_status'), s('c_actions')],
            cells: (o) => [
              Row(mainAxisSize: MainAxisSize.min, children: [Avatar(name: o.name, url: o.logoUrl, radius: 14), const SizedBox(width: 8), Text(o.orgName ?? o.name)]),
              Text(o.id),
              Text(c.session.contact(o.phone)),
              Text(o.location),
              Text(fmtDate(o.createdAt)),
              Text('${o.tournamentCount}'),
              accountBadge(s, o.status),
              _actions(context, o),
            ],
            card: (o) => Card(
              child: InkWell(
                onTap: () => _openDetail(context, o.id),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Avatar(name: o.name, url: o.logoUrl), const SizedBox(width: 10), Expanded(child: Text(o.orgName ?? o.name, style: const TextStyle(fontWeight: FontWeight.w700))), accountBadge(s, o.status)]),
                    const SizedBox(height: 6),
                    Text('${o.id} · ${o.location}'),
                    Text(c.session.contact(o.phone)),
                    Text('${s('c_tournaments')}: ${o.tournamentCount} · ${fmtDate(o.createdAt)}'),
                    Align(alignment: Alignment.centerRight, child: _actions(context, o)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _actions(BuildContext context, Organizer o) {
    final s = S.of(context);
    final c = widget.controller;
    final blocked = o.status == AccountStatus.blocked;
    final busy = c.isBusy('o:${o.id}');
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(tooltip: s('view'), icon: const Icon(Icons.visibility_outlined), onPressed: () => _openDetail(context, o.id)),
      IconButton(
        tooltip: blocked ? s('unblock') : s('block'),
        icon: Icon(blocked ? Icons.lock_open : Icons.block, color: blocked ? Colors.green : Colors.red),
        onPressed: busy ? null : () => blockFlow(context, c, organizer: true, id: o.id, name: o.name, block: !blocked),
      ),
    ]);
  }

  void _openDetail(BuildContext context, String id) {
    final s = S.of(context);
    final c = widget.controller;
    showDetailDialog(context, title: s('o_details'), child: DetailLoader<OrganizerDetail>(
      load: () => c.repo.organizerDetail(c.session, id),
      builder: (ctx, d, reload) {
        final o = d.organizer;
        final blocked = o.status == AccountStatus.blocked;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Avatar(name: o.name, url: o.logoUrl, radius: 26), const SizedBox(width: 12), Expanded(child: Text(o.name, style: Theme.of(ctx).textTheme.titleLarge)), accountBadge(s, o.status)]),
          const SizedBox(height: 8),
          InfoRow(s('c_id'), o.id),
          InfoRow(s('org_name'), o.orgName),
          InfoRow(s('c_contact'), c.session.contact(o.phone)),
          InfoRow(s('c_location'), o.location),
          InfoRow(s('c_created'), fmtDateTime(o.createdAt)),
          SectionTitle(s('t_summary')),
          if (d.statusSummary.isEmpty) Text(s('none')),
          Wrap(spacing: 8, runSpacing: 6, children: [for (final e in d.statusSummary.entries) Chip(label: Text('${s('ts_${e.key.name}')}: ${e.value}'))]),
          SectionTitle(s('created_tournaments')),
          for (final t in d.tournaments) ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(t.name), subtitle: Text(fmtDate(t.submittedAt)), trailing: tournamentBadge(s, t.status)),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: blocked ? null : FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            icon: Icon(blocked ? Icons.lock_open : Icons.block),
            label: Text(blocked ? s('unblock') : s('block')),
            onPressed: () async {
              final ok = await blockFlow(ctx, c, organizer: true, id: o.id, name: o.name, block: !blocked);
              if (ok && ctx.mounted) reload();
            },
          ),
        ]);
      },
    ));
  }
}
