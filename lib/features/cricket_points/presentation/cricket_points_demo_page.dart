import 'package:bd_sports_cricket_points_table/data/database.dart';
import 'package:bd_sports_cricket_points_table/seed_demo.dart';
import 'package:bd_sports_cricket_points_table/ui/home_page.dart' as cricket;
import 'package:bd_sports_cricket_points_table/ui/theme.dart' as cricket_theme;
import 'package:flutter/material.dart';

/// Step 1.11 Cricket Points Table with its demo tournament (developer tools only).
///
/// The module keeps its own in-memory data. It is not connected to the saved matches
/// yet: the match result of Step 1.9 does not say which team batted first, which the
/// net run rate needs (see docs/PHASE_1A_STATUS.md).
class CricketPointsDemoPage extends StatefulWidget {
  const CricketPointsDemoPage({super.key});

  @override
  State<CricketPointsDemoPage> createState() => _CricketPointsDemoPageState();
}

class _CricketPointsDemoPageState extends State<CricketPointsDemoPage> {
  final Db _db = Db();

  @override
  void initState() {
    super.initState();
    seedDemo(_db);
  }

  @override
  Widget build(BuildContext context) => Theme(
        data: cricket_theme.buildTheme(),
        child: cricket.HomePage(db: _db, demo: true),
      );
}
