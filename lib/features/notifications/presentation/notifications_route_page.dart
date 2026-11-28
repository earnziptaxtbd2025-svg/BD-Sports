import 'package:bsp_notifications_app/bsp_notifications.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/env.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/navigation/screens.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/widgets/service_not_connected_page.dart';

/// Where a notification opens in this app. The server sends paths such as
/// `/tournaments/<id>` and `/matches/<id>`.
String? appPathForNotification(String target) {
  final parts = target.split('/').where((p) => p.isNotEmpty).toList();
  if (parts.length == 2 && parts[0] == 'tournaments') {
    return AppRoutes.tournamentPath(parts[1]);
  }
  if (parts.length == 2 && parts[0] == 'matches') {
    return '/matches/${parts[1]}';
  }
  return null; // anything else is not opened (never an unknown address)
}

/// Notification Center (Step 1.13). Needs NOTIFICATIONS_API_BASE in the build.
class NotificationsRoutePage extends StatefulWidget {
  const NotificationsRoutePage({super.key});

  @override
  State<NotificationsRoutePage> createState() => _NotificationsRoutePageState();
}

class _NotificationsRoutePageState extends State<NotificationsRoutePage> {
  NotificationsController? _controller;

  @override
  void initState() {
    super.initState();
    if (Env.notificationsApiBase.isNotEmpty) {
      final token = Env.isSupabaseConfigured
          ? Supabase.instance.client.auth.currentSession?.accessToken ?? ''
          : '';
      _controller = NotificationsController(
        HttpNotificationsApi(baseUrl: Env.notificationsApiBase, token: token),
      );
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      final s = context.s;
      return ServiceNotConnectedPage(
        title: Screens.byId('notifications')?.titleFor(s.language) ??
            s.svNotConnectedTitle,
      );
    }
    return NotificationsPage(
      controller: controller,
      onNavigate: (actionType, target) {
        final path = appPathForNotification(target);
        if (path != null) {
          context.push(path);
        }
      },
    );
  }
}
