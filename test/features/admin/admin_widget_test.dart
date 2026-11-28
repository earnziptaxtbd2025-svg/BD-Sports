import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bd_sports/features/admin/data/demo_seed.dart';
import 'package:bd_sports/features/admin/models/admin_models.dart';
import 'package:bd_sports/features/admin/ui/admin_shell.dart';

// Replace YOUR_APP with the `name:` in your pubspec.yaml.

Widget host(AdminSession? s, {VoidCallback? onLogin}) => MaterialApp(
      locale: const Locale('en'),
      home: AdminPanelEntry(repository: DemoSeed.repository(latency: Duration.zero), session: s, onLoginRequired: onLogin),
    );

void main() {
  testWidgets('organizer session sees access denied', (t) async {
    await t.pumpWidget(host(const AdminSession(userId: 'org-user-1', role: AppRole.organizer)));
    expect(find.text('Access denied'), findsOneWidget);
  });

  testWidgets('no session triggers login callback', (t) async {
    var called = false;
    await t.pumpWidget(host(null, onLogin: () => called = true));
    await t.pump();
    expect(called, isTrue);
  });

  testWidgets('admin sees dashboard (wide layout) and can open approval page', (t) async {
    t.view.physicalSize = const Size(1400, 1000);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(DemoSeed.adminSession));
    await t.pumpAndSettle();
    expect(find.text('Pending tournaments'), findsWidgets);
    await t.tap(find.text('Tournament Approval').first);
    await t.pumpAndSettle();
    expect(find.text('Pending'), findsWidgets);
  });
}
