import 'package:flutter/material.dart';

import 'data/database.dart';
import 'seed_demo.dart';
import 'ui/home_page.dart';
import 'ui/theme.dart';

/// Demo data is ON by default so the app shows something right after install.
/// Build without it:  flutter build apk --dart-define=DEMO=false
const bool kDemoMode = bool.fromEnvironment('DEMO', defaultValue: true);

void main() {
  final db = Db();
  if (kDemoMode) seedDemo(db);
  runApp(CricketApp(db: db, demo: kDemoMode));
}

class CricketApp extends StatelessWidget {
  final Db db;
  final bool demo;
  const CricketApp({super.key, required this.db, this.demo = false});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cricket Points Table',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: HomePage(db: db, demo: demo),
    );
  }
}
