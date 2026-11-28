import 'dart:async';

import 'package:flutter/material.dart';

import '../controller.dart';
import '../time_format.dart';
import 'notification_card.dart';
import 'settings_view.dart';
import 'theme.dart';

/// Notification Center screen: header with bell badge + gear, filter tabs, grouped list, settings view.
class NotificationsPage extends StatefulWidget {
  final NotificationsController controller;

  /// Called when a card/action button is opened: (actionType, actionTarget).
  /// If null, a "Opening <target>" toast is shown (the original isolated-task behaviour).
  final void Function(String actionType, String actionTarget)? onNavigate;

  /// Optional: shown in the settings view as a "Disconnect" button.
  final VoidCallback? onSignOut;

  /// Clock injection for tests.
  final DateTime Function() now;

  NotificationsPage({
    super.key,
    required this.controller,
    this.onNavigate,
    this.onSignOut,
    DateTime Function()? now,
  }) : now = now ?? (() => DateTime.now().toUtc());

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> with WidgetsBindingObserver {
  StreamSubscription<String>? _sub;

  static const _tabs = [
    ['all', 'All'],
    ['tournaments', 'Tournaments'],
    ['registration', 'Registration'],
    ['matches', 'Matches'],
    ['unread', 'Unread'],
  ];

  NotificationsController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.onNavigate != null) c.onNavigate = widget.onNavigate;
    _sub = c.toasts.listen((m) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text(m), duration: const Duration(milliseconds: 2600)));
    });
    c.start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    c.foreground = state == AppLifecycleState.resumed;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final wide = MediaQuery.of(context).size.width >= 768;
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 720 : 560),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 40),
                  children: [
                    _header(),
                    if (c.view == NotificationsView.settings) ...[
                      SettingsView(controller: c),
                      if (widget.onSignOut != null)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            key: const ValueKey('signout'),
                            onPressed: widget.onSignOut,
                            child: const Text('Disconnect'),
                          ),
                        ),
                    ] else
                      ..._listBody(),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _header() {
    final badgeText = c.unread > 99 ? '99+' : '${c.unread}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 10),
      child: Row(
        children: [
          const Expanded(
            child: Text('BANGLADESH SPORTS PLATFORM',
                style: TextStyle(
                    fontWeight: FontWeight.w800, letterSpacing: 1, fontSize: 12, color: BspColors.green)),
          ),
          Semantics(
            label: 'Notifications, ${c.unread} unread',
            button: true,
            child: _IconBox(
              key: const ValueKey('bell'),
              onTap: c.showList,
              child: Badge(
                isLabelVisible: c.unread > 0,
                label: Text(badgeText, key: const ValueKey('badge')),
                backgroundColor: BspColors.green,
                textColor: BspColors.onGreen,
                child: const Icon(Icons.notifications_none, color: BspColors.text),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Semantics(
            label: 'Notification settings',
            button: true,
            child: _IconBox(
              key: const ValueKey('gear'),
              onTap: c.showSettings,
              child: const Icon(Icons.settings_outlined, color: BspColors.text),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _listBody() {
    final out = <Widget>[
      Row(
        children: [
          const Text('Notifications', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
          if (c.unread > 0) ...[
            const SizedBox(width: 8),
            Text('${c.unread} unread', style: const TextStyle(fontSize: 12, color: BspColors.muted)),
          ],
        ],
      ),
      const SizedBox(height: 10),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final t in _tabs)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  key: ValueKey('tab-${t[0]}'),
                  label: Text(t[1]),
                  selected: c.filter == t[0],
                  showCheckmark: false,
                  selectedColor: BspColors.blue,
                  backgroundColor: Colors.transparent,
                  side: BorderSide(color: c.filter == t[0] ? BspColors.blue : BspColors.line),
                  labelStyle: TextStyle(
                      color: c.filter == t[0] ? BspColors.onBlue : BspColors.muted,
                      fontWeight: c.filter == t[0] ? FontWeight.w700 : FontWeight.w400),
                  shape: const StadiumBorder(),
                  onSelected: (_) => c.setFilter(t[0]),
                ),
              ),
          ],
        ),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          key: const ValueKey('readall'),
          style: TextButton.styleFrom(foregroundColor: BspColors.blue, minimumSize: const Size(0, 44)),
          onPressed: c.unread > 0 ? c.markAllRead : null,
          child: const Text('Mark all as read'),
        ),
      ),
    ];

    if (c.status == LoadStatus.loading) {
      out.add(const Padding(
        padding: EdgeInsets.symmetric(vertical: 56),
        child: Column(children: [
          CircularProgressIndicator(color: BspColors.green, semanticsLabel: 'Loading'),
          SizedBox(height: 14),
          Text('Loading notifications…', style: TextStyle(color: BspColors.muted)),
        ]),
      ));
    } else if (c.status == LoadStatus.error) {
      out.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 10),
        child: Column(children: [
          const Text('Couldn’t load notifications',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: BspColors.danger)),
          const SizedBox(height: 6),
          Text(c.error ?? '', textAlign: TextAlign.center, style: const TextStyle(color: BspColors.muted)),
          const SizedBox(height: 14),
          FilledButton(
            key: const ValueKey('retry'),
            style: FilledButton.styleFrom(backgroundColor: BspColors.green, foregroundColor: BspColors.onGreen),
            onPressed: c.load,
            child: const Text('Try again'),
          ),
        ]),
      ));
    } else if (c.items.isEmpty) {
      out.add(const Padding(
        padding: EdgeInsets.symmetric(vertical: 56, horizontal: 10),
        child: Column(children: [
          Icon(Icons.check_circle_outline, size: 72, color: BspColors.green),
          SizedBox(height: 14),
          Text("You're all caught up!", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          SizedBox(height: 4),
          Text('New tournaments and match updates will show up here.',
              textAlign: TextAlign.center, style: TextStyle(color: BspColors.muted)),
        ]),
      ));
    } else {
      final now = widget.now();
      var last = '';
      for (final n in c.items) {
        final g = dayGroup(n.createdAt, now);
        if (g != last) {
          out.add(Padding(
            padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
            child: Text(g.toUpperCase(),
                style: const TextStyle(fontSize: 12, letterSpacing: 1.2, color: BspColors.muted)),
          ));
          last = g;
        }
        out.add(NotificationCard(
          key: ValueKey('card-${n.id}'),
          n: n,
          onOpen: () => c.open(n.id),
          onToggle: () => c.toggleRead(n.id),
          onDelete: () => c.delete(n.id),
        ));
      }
      if (c.cursor != null) {
        out.add(Center(
          child: FilledButton(
            key: const ValueKey('more'),
            style: FilledButton.styleFrom(backgroundColor: BspColors.green, foregroundColor: BspColors.onGreen),
            onPressed: () => c.load(more: true),
            child: const Text('Load more'),
          ),
        ));
      }
    }
    return out;
  }
}

class _IconBox extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  const _IconBox({super.key, required this.child, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: BspColors.card,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14), side: const BorderSide(color: BspColors.line)),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox(width: 44, height: 44, child: Center(child: child)),
        ),
      );
}
