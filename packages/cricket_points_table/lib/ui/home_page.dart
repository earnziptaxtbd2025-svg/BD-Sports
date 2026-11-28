import 'package:flutter/material.dart';

import '../core/app_error.dart';
import '../data/database.dart';
import '../service.dart' as svc;
import 'standings_page.dart';
import 'theme.dart';
import 'widgets.dart';

/// Entry screen: loads the tournament list, auto-opens a single tournament,
/// or lets the user choose one (same flow as load() in the HTML page).
class HomePage extends StatefulWidget {
  final Db db;
  final bool demo;
  const HomePage({super.key, required this.db, this.demo = false});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<svc.TournamentSummary>? _list;
  int? _tid;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    try {
      final list = svc.listTournaments(widget.db);
      setState(() {
        _list = list;
        _error = null;
        if (list.length == 1) _tid = list.first.id;
      });
    } on AppError catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Could not load standings. Try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -1.2),
            radius: 1.1,
            colors: [Color(0x5516307A), Colors.transparent],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _brand(),
                    if (widget.demo) _demoNote(),
                    _body(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _brand() {
    final canSwitch = (_list?.length ?? 0) > 1 && _tid != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 4, 2, 10),
      child: Row(
        children: [
          const Expanded(
            child: Text.rich(
              TextSpan(
                style: TextStyle(color: AppColors.mute, fontSize: 13),
                children: [
                  TextSpan(
                      text: 'BANGLADESH SPORTS PLATFORM',
                      style: TextStyle(
                          color: AppColors.green, fontWeight: FontWeight.w700)),
                  TextSpan(text: ' · Cricket'),
                ],
              ),
            ),
          ),
          if (canSwitch)
            TextButton(
              onPressed: () => setState(() => _tid = null),
              child: const Text('Change'),
            ),
        ],
      ),
    );
  }

  Widget _demoNote() => const Padding(
        padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Text(
          'DEMO DATA — local preview only (not real tournament results).',
          style: TextStyle(color: AppColors.amber, fontSize: 12),
        ),
      );

  Widget _body() {
    if (_error != null) {
      return StateBox(text: _error!, error: true, onRetry: _load);
    }
    final list = _list;
    if (list == null) return const StateBox(text: 'Loading standings…');
    if (list.isEmpty) return const StateBox(text: 'No cricket tournaments yet.');
    if (_tid == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 18, 4, 8),
            child: Text('Choose a tournament',
                style: TextStyle(
                    fontSize: 15,
                    color: AppColors.green,
                    fontWeight: FontWeight.w700)),
          ),
          for (final t in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton(
                onPressed: () => setState(() => _tid = t.id),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.text,
                  backgroundColor: AppColors.card,
                  side: const BorderSide(color: AppColors.line),
                  shape: const StadiumBorder(),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                child: Text('${t.name} · ${t.format}'),
              ),
            ),
        ],
      );
    }
    return StandingsPage(db: widget.db, tournamentId: _tid!);
  }
}
