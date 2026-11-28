import 'package:flutter/material.dart';

import '../data/admin_repository.dart';
import '../l10n/admin_strings.dart';
import '../models/admin_models.dart';
import '../state/admin_controller.dart';
import 'dashboard_page.dart';
import 'people_pages.dart';
import 'report_log_pages.dart';
import 'tournament_pages.dart';
import 'widgets.dart';

/// ENTRY POINT. Put this widget behind your admin route:
///
///   AdminPanelEntry(repository: repo, session: currentAdminSession,
///       onLoginRequired: () => goToLogin(), onLogout: () => signOut())
///
/// The gate here is only UX; the repository enforces 401/403 itself.
class AdminPanelEntry extends StatefulWidget {
  const AdminPanelEntry({super.key, required this.repository, required this.session, this.onLoginRequired, this.onLogout});
  final AdminRepository repository;
  final AdminSession? session;
  final VoidCallback? onLoginRequired;
  final VoidCallback? onLogout;
  @override
  State<AdminPanelEntry> createState() => _AdminPanelEntryState();
}

class _AdminPanelEntryState extends State<AdminPanelEntry> {
  AdminController? _controller;

  bool get _allowed => widget.session != null && widget.session!.role == AppRole.admin && !widget.session!.isBlocked;

  @override
  void initState() {
    super.initState();
    if (widget.session == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onLoginRequired?.call());
    } else if (_allowed) {
      _controller = AdminController(repo: widget.repository, session: widget.session!);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    if (widget.session == null) {
      return Scaffold(body: StateMessage(icon: Icons.lock_outline, text: s('login_required'), actionLabel: s('login'), onAction: widget.onLoginRequired));
    }
    if (!_allowed || _controller == null) {
      return Scaffold(appBar: AppBar(title: Text(s('access_denied'))), body: StateMessage(icon: Icons.gpp_bad_outlined, text: s('err_forbidden')));
    }
    return AdminShell(controller: _controller!, onLogout: widget.onLogout);
  }
}

class AdminShell extends StatefulWidget {
  const AdminShell({super.key, required this.controller, this.onLogout});
  final AdminController controller;
  final VoidCallback? onLogout;
  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  AdminSection _current = AdminSection.dashboard;

  @override
  void initState() {
    super.initState();
    widget.controller.loadDashboard();
  }

  static const _icons = {
    AdminSection.dashboard: Icons.dashboard_outlined,
    AdminSection.tournaments: Icons.fact_check_outlined,
    AdminSection.users: Icons.people_outline,
    AdminSection.organizers: Icons.badge_outlined,
    AdminSection.reports: Icons.flag_outlined,
    AdminSection.logs: Icons.history,
  };

  String _title(S s, AdminSection a) {
    switch (a) {
      case AdminSection.dashboard:
        return s('nav_dashboard');
      case AdminSection.tournaments:
        return s('nav_tournaments');
      case AdminSection.users:
        return s('nav_users');
      case AdminSection.organizers:
        return s('nav_organizers');
      case AdminSection.reports:
        return s('nav_reports');
      case AdminSection.logs:
        return s('nav_logs');
    }
  }

  Widget _body() {
    final c = widget.controller;
    switch (_current) {
      case AdminSection.dashboard:
        return DashboardPage(controller: c, onNavigate: _go);
      case AdminSection.tournaments:
        return TournamentApprovalPage(controller: c);
      case AdminSection.users:
        return UsersPage(controller: c);
      case AdminSection.organizers:
        return OrganizersPage(controller: c);
      case AdminSection.reports:
        return ReportsPage(controller: c);
      case AdminSection.logs:
        return ActionHistoryPage(controller: c);
    }
  }

  void _go(AdminSection a) => setState(() => _current = a);

  Widget _nav(BuildContext context, {required bool closeOnTap}) {
    final s = S.of(context);
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final pending = widget.controller.dashboard?.pendingTournaments ?? 0;
        return SafeArea(
          child: ListView(children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 20, 16, 12), child: Text(s('admin_panel'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
            for (final a in AdminSection.values)
              ListTile(
                leading: Icon(_icons[a]),
                title: Text(_title(s, a)),
                selected: _current == a,
                trailing: (a == AdminSection.tournaments && pending > 0) ? Badge(label: Text('$pending')) : null,
                onTap: () {
                  _go(a);
                  if (closeOnTap) Navigator.pop(context);
                },
              ),
            if (widget.onLogout != null) ...[
              const Divider(),
              ListTile(leading: const Icon(Icons.logout), title: Text(s('logout')), onTap: widget.onLogout),
            ],
          ]),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= 1000) {
        return Scaffold(
          body: Row(children: [
            SizedBox(width: 260, child: _nav(context, closeOnTap: false)),
            const VerticalDivider(width: 1),
            Expanded(
              child: Column(children: [
                Material(
                  elevation: 0,
                  child: Container(
                    height: 56,
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(_title(s, _current), style: Theme.of(context).textTheme.titleLarge),
                  ),
                ),
                const Divider(height: 1),
                Expanded(child: _body()),
              ]),
            ),
          ]),
        );
      }
      return Scaffold(
        appBar: AppBar(title: Text(_title(s, _current))),
        drawer: Drawer(child: _nav(context, closeOnTap: true)),
        body: _body(),
      );
    });
  }
}
