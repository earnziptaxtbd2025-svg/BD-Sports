import 'package:bd_sports_cricket_points_table/data/database.dart';
import 'package:bd_sports_cricket_points_table/main.dart';
import 'package:bd_sports_cricket_points_table/seed_demo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('demo tournament standings are shown', (tester) async {
    final db = Db();
    seedDemo(db);
    await tester.pumpWidget(CricketApp(db: db, demo: true));
    await tester.pumpAndSettle();

    expect(find.text('Demo T20 League'), findsOneWidget);
    expect(find.text('Group A'), findsWidgets);
    expect(find.text('Rangpur Tigers'), findsWidgets);
  });

  testWidgets('empty database shows the empty state', (tester) async {
    await tester.pumpWidget(CricketApp(db: Db()));
    await tester.pumpAndSettle();
    expect(find.text('No cricket tournaments yet.'), findsOneWidget);
  });
}
