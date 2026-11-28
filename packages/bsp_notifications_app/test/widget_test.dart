import 'package:bsp_notifications_app/bsp_notifications.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeApi implements NotificationsApi {
  List<AppNotification> all;
  Map<String, bool> prefs = {for (final s in prefSettings) s.key: true};
  bool failPrefs = false;
  FakeApi(this.all);

  int get _unread => all.where((n) => !n.isRead).length;

  @override
  Future<NotificationPage> list({int limit = 20, int? cursor, String filter = 'all', String? type}) async {
    var rows = all.where((n) {
      switch (filter) {
        case 'unread':
          return !n.isRead;
        case 'tournaments':
          return n.type == 'new_tournament';
        case 'registration':
          return n.type.startsWith('registration');
        case 'matches':
          return n.type == 'match_schedule_change' || n.type == 'tomorrow_match';
        default:
          return true;
      }
    }).toList()
      ..sort((a, b) => b.id.compareTo(a.id));
    if (cursor != null) rows = rows.where((n) => n.id < cursor).toList();
    final page = rows.take(limit).toList();
    return NotificationPage(page, rows.length > limit ? page.last.id : null, _unread);
  }

  @override
  Future<int> unreadCount() async => _unread;

  @override
  Future<int> markRead(int id) async {
    all.firstWhere((n) => n.id == id).isRead = true;
    return _unread;
  }

  @override
  Future<int> markUnread(int id) async {
    all.firstWhere((n) => n.id == id).isRead = false;
    return _unread;
  }

  @override
  Future<int> markAllRead() async {
    for (final n in all) {
      n.isRead = true;
    }
    return 0;
  }

  @override
  Future<int> delete(int id) async {
    all.removeWhere((n) => n.id == id);
    return _unread;
  }

  @override
  Future<Map<String, bool>> getPreferences() async => Map.of(prefs);

  @override
  Future<Map<String, bool>> updatePreferences(Map<String, bool> changes) async {
    if (failPrefs) throw ApiException('nope');
    prefs = {...prefs, ...changes};
    return Map.of(prefs);
  }

  @override
  Future<void> registerDevice(String token, String platform) async {}

  @override
  Future<void> unregisterDevice(String token) async {}
}

AppNotification note(int id, {String type = 'new_tournament', bool read = false, DateTime? at}) => AppNotification(
      id: id,
      type: type,
      title: 'Title $id',
      message: 'Line one\nLine two',
      actionType: type == 'registration_started' ? 'register' : 'view_tournament',
      actionTarget: '/tournaments/$id',
      createdAt: at ?? DateTime.utc(2026, 11, 26, 8, 0),
      isRead: read,
    );

Future<NotificationsController> pump(WidgetTester tester, FakeApi api,
    {void Function(String, String)? onNavigate}) async {
  await tester.binding.setSurfaceSize(const Size(800, 2400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final c = NotificationsController(api, pollInterval: Duration.zero);
  addTearDown(c.dispose);
  await tester.pumpWidget(MaterialApp(
    theme: bspTheme(),
    home: NotificationsPage(controller: c, onNavigate: onNavigate, now: () => DateTime.utc(2026, 11, 26, 10, 0)),
  ));
  await tester.pumpAndSettle();
  return c;
}

void main() {
  testWidgets('shows cards, NEW pill, unread badge and day groups', (tester) async {
    final api = FakeApi([
      note(1, read: true, at: DateTime.utc(2026, 11, 20, 8, 0)),
      note(2, type: 'registration_started'),
      note(3, at: DateTime.utc(2026, 11, 25, 8, 0)),
    ]);
    await pump(tester, api);
    expect(find.text('Title 2'), findsOneWidget);
    expect(find.text('Register Now'), findsOneWidget);
    expect(find.text('NEW'), findsNWidgets(2));
    expect(find.byKey(const ValueKey('badge')), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('YESTERDAY'), findsOneWidget);
    expect(find.text('EARLIER'), findsOneWidget);
  });

  testWidgets('empty state', (tester) async {
    await pump(tester, FakeApi([]));
    expect(find.text("You're all caught up!"), findsOneWidget);
  });

  testWidgets('mark as read, mark as unread, delete', (tester) async {
    final api = FakeApi([note(1), note(2)]);
    await pump(tester, api);
    await tester.tap(find.byKey(const ValueKey('toggle-1')));
    await tester.pumpAndSettle();
    expect(api.all.firstWhere((n) => n.id == 1).isRead, true);
    expect(find.text('Mark as unread'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('toggle-1')));
    await tester.pumpAndSettle();
    expect(api.all.firstWhere((n) => n.id == 1).isRead, false);
    await tester.tap(find.byKey(const ValueKey('delete-2')));
    await tester.pumpAndSettle();
    expect(find.text('Title 2'), findsNothing);
  });

  testWidgets('mark all as read clears badge', (tester) async {
    final api = FakeApi([note(1), note(2)]);
    final c = await pump(tester, api);
    await tester.tap(find.byKey(const ValueKey('readall')));
    await tester.pumpAndSettle();
    expect(c.unread, 0);
    expect(find.text('NEW'), findsNothing);
    expect(find.byKey(const ValueKey('badge')), findsNothing);
  });

  testWidgets('open marks read and calls onNavigate', (tester) async {
    final api = FakeApi([note(1)]);
    String? type, target;
    await pump(tester, api, onNavigate: (t, g) {
      type = t;
      target = g;
    });
    await tester.tap(find.byKey(const ValueKey('open-1')));
    await tester.pumpAndSettle();
    expect([type, target], ['view_tournament', '/tournaments/1']);
    expect(api.all.first.isRead, true);
  });

  testWidgets('tabs filter and unread tab', (tester) async {
    final api = FakeApi([note(1, read: true), note(2, type: 'tomorrow_match'), note(3, type: 'registration_closed')]);
    await pump(tester, api);
    await tester.tap(find.byKey(const ValueKey('tab-matches')));
    await tester.pumpAndSettle();
    expect(find.text('Title 2'), findsOneWidget);
    expect(find.text('Title 1'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('tab-unread')));
    await tester.pumpAndSettle();
    expect(find.text('Title 1'), findsNothing);
    expect(find.text('Title 3'), findsOneWidget);
  });

  testWidgets('load more paginates', (tester) async {
    final api = FakeApi([for (var i = 1; i <= 25; i++) note(i)]);
    final c = await pump(tester, api);
    expect(c.items.length, 20);
    expect(find.byKey(const ValueKey('more')), findsOneWidget);
    await c.load(more: true);
    await tester.pumpAndSettle();
    expect(c.items.length, 25);
    expect(find.byKey(const ValueKey('more')), findsNothing);
  });

  testWidgets('settings: five switches, toggle saves, failure reverts', (tester) async {
    final api = FakeApi([note(1)]);
    await pump(tester, api);
    await tester.tap(find.byKey(const ValueKey('gear')));
    await tester.pumpAndSettle();
    expect(find.text('Notification Settings'), findsOneWidget);
    for (final s in prefSettings) {
      expect(find.byKey(ValueKey('pref-${s.key}')), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('pref-new_tournaments')));
    await tester.pumpAndSettle();
    expect(api.prefs['new_tournaments'], false);
    expect(find.text('Saved ✓'), findsOneWidget);
    api.failPrefs = true;
    await tester.tap(find.byKey(const ValueKey('pref-tomorrow_matches')));
    await tester.pumpAndSettle();
    expect(api.prefs['tomorrow_matches'], true);
    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(find.text('Notifications'), findsOneWidget);
  });

  testWidgets('error state with retry', (tester) async {
    final api = _FailingOnce();
    await pump(tester, api);
    expect(find.text('Couldn’t load notifications'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('retry')));
    await tester.pumpAndSettle();
    expect(find.text("You're all caught up!"), findsOneWidget);
  });

  test('time helpers use Asia/Dhaka', () {
    final now = DateTime.utc(2026, 11, 26, 10, 0);
    expect(dayGroup(DateTime.utc(2026, 11, 25, 19, 0), now), 'Today'); // 26 Nov 01:00 Dhaka
    expect(dayGroup(DateTime.utc(2026, 11, 25, 17, 0), now), 'Yesterday'); // 25 Nov 23:00 Dhaka
    expect(whenLabel(DateTime.utc(2026, 11, 26, 9, 0)), '26 Nov, 3:00 PM');
  });
}

class _FailingOnce extends FakeApi {
  bool failed = false;
  _FailingOnce() : super([]);

  @override
  Future<NotificationPage> list({int limit = 20, int? cursor, String filter = 'all', String? type}) async {
    if (!failed) {
      failed = true;
      throw ApiException('Network problem. Please try again.');
    }
    return super.list(limit: limit, cursor: cursor, filter: filter, type: type);
  }
}
