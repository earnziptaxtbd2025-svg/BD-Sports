import 'package:flutter/material.dart';

import '../l10n/admin_strings.dart';
import '../models/admin_models.dart';
import '../state/admin_controller.dart';
import 'widgets.dart';

/// Approve flow: confirm -> backend call (re-validated there) -> message.
Future<bool> approveFlow(BuildContext context, AdminController c, Tournament t) async {
  final s = S.of(context);
  final ok = await showConfirm(context,
      title: s('q_approve_t'), message: t.name, confirmLabel: s('approve'));
  if (ok == null) return false;
  final err = await c.approve(t);
  if (!context.mounted) return err == null;
  if (err == null) {
    showSnack(context, s('ok_approved'));
  } else {
    showSnack(context, errorText(s, err), error: true);
  }
  return err == null;
}

Future<bool> rejectFlow(BuildContext context, AdminController c, Tournament t) async {
  final s = S.of(context);
  final r = await showConfirm(context,
      title: s('q_reject_t'),
      message: t.name,
      confirmLabel: s('reject'),
      destructive: true,
      askReason: true,
      reasonRequired: true,
      reasonLabel: s('reject_reason'),
      quickReasons: [s('qr_poster'), s('qr_ground'), s('qr_dates'), s('qr_duplicate')]);
  if (r == null) return false;
  final err = await c.reject(t, r.reason);
  if (!context.mounted) return err == null;
  if (err == null) {
    showSnack(context, s('ok_rejected'));
  } else {
    showSnack(context, errorText(s, err), error: true);
  }
  return err == null;
}

void openTournamentDetail(BuildContext context, AdminController c, String id) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TournamentDetailPage(controller: c, id: id)));
}

class TournamentApprovalPage extends StatefulWidget {
  const TournamentApprovalPage({super.key, required this.controller});
  final AdminController controller;
  @override
  State<TournamentApprovalPage> createState() => _TournamentApprovalPageState();
}

class _TournamentApprovalPageState extends State<TournamentApprovalPage> {
  @override
  void initState() {
    super.initState();
    widget.controller.tournaments.ensureLoaded();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final c = widget.controller;
    final pc = c.tournaments;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) => Column(children: [
        Toolbar(children: [
          SizedBox(width: 300, child: SearchBox(hint: s('search_tournament'), initial: pc.search, onChanged: pc.setSearch)),
          ChipFilter(
            options: {'pending': s('f_pending'), 'published': s('f_published'), 'rejected': s('f_rejected'), 'all': s('f_all')},
            selected: pc.filters['status'] ?? 'pending',
            onSelected: (v) => pc.setFilter('status', v),
          ),
        ]),
        Expanded(
          child: PagedView<Tournament>(
            controller: pc,
            columns: [
              s('c_tournament'), s('c_sport'), s('c_location'), s('c_organizer'), s('c_reg_period'),
              s('c_fee'), s('c_status'), s('c_submitted'), s('c_actions'),
            ],
            cells: (t) => [
              Row(mainAxisSize: MainAxisSize.min, children: [Avatar(name: t.name, url: t.logoUrl, radius: 14), const SizedBox(width: 8), ConstrainedBox(constraints: const BoxConstraints(maxWidth: 180), child: Text(t.name, overflow: TextOverflow.ellipsis))]),
              Text(t.sport),
              ConstrainedBox(constraints: const BoxConstraints(maxWidth: 160), child: Text(t.locationLabel, overflow: TextOverflow.ellipsis)),
              Text(t.organizerName),
              Text('${fmtDate(t.regStart)} – ${fmtDate(t.regEnd)}'),
              Text(fmtMoney(s, t.regFee)),
              tournamentBadge(s, t.status),
              Text(fmtDate(t.submittedAt)),
              _rowActions(context, t),
            ],
            card: (t) => _card(context, t),
          ),
        ),
      ]),
    );
  }

  Widget _rowActions(BuildContext context, Tournament t) {
    final s = S.of(context);
    final c = widget.controller;
    final busy = c.isBusy('t:${t.id}');
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(tooltip: s('view'), icon: const Icon(Icons.visibility_outlined), onPressed: () => openTournamentDetail(context, c, t.id)),
      if (t.status == TournamentStatus.pendingApproval) ...[
        IconButton(tooltip: s('approve'), icon: const Icon(Icons.check_circle_outline, color: Colors.green), onPressed: busy ? null : () => approveFlow(context, c, t)),
        IconButton(tooltip: s('reject'), icon: const Icon(Icons.cancel_outlined, color: Colors.red), onPressed: busy ? null : () => rejectFlow(context, c, t)),
      ],
    ]);
  }

  Widget _card(BuildContext context, Tournament t) {
    final s = S.of(context);
    return Card(
      child: InkWell(
        onTap: () => openTournamentDetail(context, widget.controller, t.id),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Avatar(name: t.name, url: t.logoUrl),
              const SizedBox(width: 10),
              Expanded(child: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700))),
              tournamentBadge(s, t.status),
            ]),
            const SizedBox(height: 8),
            Text('${t.sport} · ${t.locationLabel}'),
            Text('${s('c_organizer')}: ${t.organizerName}'),
            Text('${s('c_reg_period')}: ${fmtDate(t.regStart)} – ${fmtDate(t.regEnd)}'),
            Text('${s('c_fee')}: ${fmtMoney(s, t.regFee)} · ${s('c_submitted')}: ${fmtDate(t.submittedAt)}'),
            if (t.status == TournamentStatus.pendingApproval) Align(alignment: Alignment.centerRight, child: _rowActions(context, t)),
          ]),
        ),
      ),
    );
  }
}

class TournamentDetailPage extends StatefulWidget {
  const TournamentDetailPage({super.key, required this.controller, required this.id});
  final AdminController controller;
  final String id;
  @override
  State<TournamentDetailPage> createState() => _TournamentDetailPageState();
}

class _TournamentDetailPageState extends State<TournamentDetailPage> {
  late Future<Tournament> _f = _load();
  Future<Tournament> _load() => widget.controller.repo.tournamentDetail(widget.controller.session, widget.id);
  void _reload() => setState(() => _f = _load());

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s('t_details'))),
      body: FutureBuilder<Tournament>(
        future: _f,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) {
            return StateMessage(icon: Icons.error_outline, text: s('err_tournament_nf'), actionLabel: s('retry'), onAction: _reload);
          }
          final t = snap.data!;
          final sess = widget.controller.session;
          return Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.all(16), children: [
                PosterBox(url: t.posterUrl),
                const SizedBox(height: 12),
                Row(children: [Expanded(child: Text(t.name, style: Theme.of(context).textTheme.headlineSmall)), tournamentBadge(s, t.status)]),
                SectionTitle(s('sec_basic')),
                InfoRow(s('c_sport'), t.sport),
                InfoRow(s('description'), t.description),
                InfoRow(s('c_organizer'), t.organizerName),
                InfoRow(s('contact'), sess.contact(t.organizerPhone)),
                SectionTitle(s('sec_location')),
                InfoRow(s('division'), t.division),
                InfoRow(s('district'), t.district),
                InfoRow(s('upazila'), t.upazila),
                InfoRow(s('union'), t.union),
                InfoRow(s('village'), t.village),
                InfoRow(s('ground'), t.groundName),
                InfoRow(s('map_link'), t.mapLink),
                SectionTitle(s('sec_rules')),
                InfoRow(s('format'), t.format),
                InfoRow(s('team_limit'), t.teamLimit?.toString()),
                InfoRow(s('c_fee'), fmtMoney(s, t.regFee)),
                InfoRow(s('age_limit'), t.ageLimit),
                InfoRow(s('reg_start'), fmtDate(t.regStart)),
                InfoRow(s('reg_end'), fmtDate(t.regEnd)),
                InfoRow(s('t_start'), fmtDate(t.startDate)),
                InfoRow(s('t_end'), fmtDate(t.endDate)),
                InfoRow(s('match_time'), t.matchTime),
                SectionTitle(s('sec_prize')),
                InfoRow(s('prize_champion'), t.championPrize),
                InfoRow(s('prize_runner'), t.runnerUpPrize),
                InfoRow(s('prize_third'), t.thirdPrize),
                InfoRow(s('prize_individual'), t.individualAwards),
                SectionTitle(s('sec_status')),
                InfoRow(s('c_status'), s('ts_${t.status.name}')),
                InfoRow(s('c_submitted'), fmtDateTime(t.submittedAt)),
                InfoRow(s('approved_by'), t.approvedBy),
                InfoRow(s('approved_at'), fmtDateTime(t.approvedAt)),
                InfoRow(s('reject_reason'), t.rejectionReason),
                InfoRow(s('prev_decision'), t.previousDecision),
              ]),
            ),
            if (t.status == TournamentStatus.pendingApproval)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade700),
                        icon: const Icon(Icons.close),
                        label: Text(s('reject')),
                        onPressed: widget.controller.isBusy('t:${t.id}') ? null : () async { await rejectFlow(context, widget.controller, t); if (mounted) _reload(); },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        icon: const Icon(Icons.check),
                        label: Text(s('approve')),
                        onPressed: widget.controller.isBusy('t:${t.id}') ? null : () async { await approveFlow(context, widget.controller, t); if (mounted) _reload(); },
                      ),
                    ),
                  ]),
                ),
              ),
          ]);
        },
      ),
    );
  }
}
