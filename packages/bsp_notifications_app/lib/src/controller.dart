import 'dart:async';

import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'models.dart';

enum NotificationsView { list, settings }

enum LoadStatus { loading, ok, error }

/// State + actions of the Notification Center (port of the web UI's `state` + handlers).
class NotificationsController extends ChangeNotifier {
  final NotificationsApi api;

  /// Unread-count polling period; [Duration.zero] disables polling (tests).
  final Duration pollInterval;

  NotificationsController(this.api, {this.pollInterval = const Duration(seconds: 20)});

  NotificationsView view = NotificationsView.list;
  String filter = 'all'; // all | tournaments | registration | matches | unread
  List<AppNotification> items = [];
  int? cursor;
  int unread = 0;
  LoadStatus status = LoadStatus.loading;
  String? error;
  Map<String, bool>? prefs;
  bool prefsSaved = false;

  /// Set false while the app is in the background to pause polling.
  bool foreground = true;

  final _toasts = StreamController<String>.broadcast();
  Stream<String> get toasts => _toasts.stream;

  /// Navigation hook: (actionType, actionTarget). Defaults to a toast like the web UI.
  void Function(String actionType, String actionTarget)? onNavigate;

  Timer? _timer;
  bool _disposed = false;

  void start() {
    load();
    if (pollInterval > Duration.zero) {
      _timer?.cancel();
      _timer = Timer.periodic(pollInterval, (_) => _poll());
    }
  }

  void toast(String message) {
    if (!_toasts.isClosed) _toasts.add(message);
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  void _setBadge(int n) => unread = n;

  Future<void> _poll() async {
    if (!foreground) return;
    try {
      final n = await api.unreadCount();
      if (n != unread) {
        _setBadge(n);
        notifyListeners();
        if (view == NotificationsView.list) await load();
      }
    } catch (_) {
      // polling failures are silent
    }
  }

  Future<void> load({bool more = false}) async {
    if (!more) {
      status = LoadStatus.loading;
      items = [];
      cursor = null;
      notifyListeners();
    }
    try {
      final d = await api.list(cursor: more ? cursor : null, filter: filter);
      items = [...items, ...d.items];
      cursor = d.nextCursor;
      _setBadge(d.unreadCount);
      status = LoadStatus.ok;
    } catch (e) {
      status = LoadStatus.error;
      error = e.toString();
    }
    notifyListeners();
  }

  Future<void> setFilter(String f) {
    filter = f;
    return load();
  }

  Future<void> showList() {
    view = NotificationsView.list;
    return load();
  }

  Future<void> showSettings() async {
    view = NotificationsView.settings;
    prefsSaved = false;
    notifyListeners();
    try {
      prefs = await api.getPreferences();
      notifyListeners();
    } catch (e) {
      toast(e.toString());
    }
  }

  Future<void> open(int id) async {
    final i = items.indexWhere((x) => x.id == id);
    if (i < 0) return;
    final n = items[i];
    try {
      if (!n.isRead) {
        _setBadge(await api.markRead(id));
        n.isRead = true;
      }
      final cb = onNavigate;
      if (cb != null) {
        cb(n.actionType, n.actionTarget);
      } else {
        toast('Opening ${n.actionTarget}');
      }
      notifyListeners();
    } catch (e) {
      toast(e.toString());
    }
  }

  Future<void> toggleRead(int id) async {
    final i = items.indexWhere((x) => x.id == id);
    if (i < 0) return;
    final n = items[i];
    final read = !n.isRead;
    try {
      _setBadge(read ? await api.markRead(id) : await api.markUnread(id));
      n.isRead = read;
      notifyListeners();
    } catch (e) {
      toast(e.toString());
    }
  }

  Future<void> delete(int id) async {
    try {
      _setBadge(await api.delete(id));
      items = items.where((x) => x.id != id).toList();
      notifyListeners();
    } catch (e) {
      toast(e.toString());
    }
  }

  Future<void> markAllRead() async {
    try {
      _setBadge(await api.markAllRead());
      for (final n in items) {
        n.isRead = true;
      }
      if (filter == 'unread') {
        await load();
      } else {
        notifyListeners();
      }
    } catch (e) {
      toast(e.toString());
    }
  }

  /// Optimistic toggle; reverts and shows a toast when the server rejects it.
  Future<void> setPref(String key, bool value) async {
    final current = prefs;
    if (current == null) return;
    current[key] = value;
    prefsSaved = false;
    notifyListeners();
    try {
      prefs = await api.updatePreferences({key: value});
      prefsSaved = true;
    } catch (e) {
      current[key] = !value;
      prefs = current;
      toast('Couldn’t save: $e');
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _toasts.close();
    super.dispose();
  }
}
