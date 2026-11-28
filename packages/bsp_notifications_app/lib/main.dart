import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bsp_notifications.dart';

/// Build-time defaults (for CI / dev builds):
///   flutter run --dart-define=BSP_API_BASE=http://10.0.2.2:8000 --dart-define=BSP_TOKEN=<token from seed>
const String _defaultBase = String.fromEnvironment('BSP_API_BASE', defaultValue: 'http://10.0.2.2:8000');
const String _defaultToken = String.fromEnvironment('BSP_TOKEN');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BspApp());
}

class BspApp extends StatelessWidget {
  const BspApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Bangladesh Sports Platform',
        debugShowCheckedModeBanner: false,
        theme: bspTheme(),
        home: const _Gate(),
      );
}

/// Shows the sign-in screen until a server URL + token are known (replaces the web UI's `#token=` link).
class _Gate extends StatefulWidget {
  const _Gate();

  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  String? _base, _token;
  bool _ready = false;
  NotificationsController? _controller;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    String? b, t;
    try {
      final p = await SharedPreferences.getInstance();
      b = p.getString('bsp_base');
      t = p.getString('bsp_token');
    } catch (_) {}
    _base = b ?? _defaultBase;
    _token = (t != null && t.isNotEmpty) ? t : (_defaultToken.isEmpty ? null : _defaultToken);
    _connect();
    if (mounted) setState(() => _ready = true);
  }

  void _connect() {
    final old = _controller;
    // dispose after the frame so a still-mounted page never listens to a disposed controller
    WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
    final token = _token;
    _controller = (token == null || token.isEmpty)
        ? null
        : NotificationsController(HttpNotificationsApi(baseUrl: _base!, token: token));
  }

  Future<void> _save(String base, String token) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('bsp_base', base);
      await p.setString('bsp_token', token);
    } catch (_) {}
    setState(() {
      _base = base;
      _token = token;
      _connect();
    });
  }

  Future<void> _signOut() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove('bsp_token');
    } catch (_) {}
    setState(() {
      _token = null;
      _connect();
    });
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator(color: BspColors.green)));
    }
    final c = _controller;
    if (c == null) {
      return ConnectPage(initialBase: _base ?? _defaultBase, onConnect: _save);
    }
    return NotificationsPage(key: ValueKey(_token), controller: c, onSignOut: _signOut);
  }
}

class ConnectPage extends StatefulWidget {
  final String initialBase;
  final Future<void> Function(String base, String token) onConnect;
  const ConnectPage({super.key, required this.initialBase, required this.onConnect});

  @override
  State<ConnectPage> createState() => _ConnectPageState();
}

class _ConnectPageState extends State<ConnectPage> {
  late final TextEditingController _base = TextEditingController(text: widget.initialBase);
  final TextEditingController _token = TextEditingController();

  @override
  void dispose() {
    _base.dispose();
    _token.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.all(20),
                shrinkWrap: true,
                children: [
                  const Text('BANGLADESH SPORTS PLATFORM',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, letterSpacing: 1, fontSize: 12, color: BspColors.green)),
                  const SizedBox(height: 10),
                  const Text('Connect', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  const Text('Enter the API address and the sign-in token printed by the seed script.',
                      style: TextStyle(color: BspColors.muted)),
                  const SizedBox(height: 16),
                  TextField(
                      key: const ValueKey('base'),
                      controller: _base,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(labelText: 'API address', border: OutlineInputBorder())),
                  const SizedBox(height: 12),
                  TextField(
                      key: const ValueKey('token'),
                      controller: _token,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'Token', border: OutlineInputBorder())),
                  const SizedBox(height: 16),
                  FilledButton(
                    key: const ValueKey('connect'),
                    style: FilledButton.styleFrom(
                        backgroundColor: BspColors.green,
                        foregroundColor: BspColors.onGreen,
                        minimumSize: const Size(0, 48)),
                    onPressed: () {
                      final b = _base.text.trim(), t = _token.text.trim();
                      if (b.isNotEmpty && t.isNotEmpty) widget.onConnect(b, t);
                    },
                    child: const Text('Connect'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
