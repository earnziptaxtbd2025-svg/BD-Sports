/// Embed the Notification Center in an existing app:
///
/// ```dart
/// final api = HttpNotificationsApi(baseUrl: 'https://api.example.com', token: userToken);
/// final controller = NotificationsController(api);
/// NotificationsPage(controller: controller, onNavigate: (type, target) => router.go(target));
/// ```
library bsp_notifications;

export 'src/api_client.dart';
export 'src/controller.dart';
export 'src/models.dart';
export 'src/time_format.dart';
export 'src/ui/notifications_page.dart';
export 'src/ui/theme.dart';
