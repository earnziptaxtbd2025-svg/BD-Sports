/// One entry of the user's notification inbox (mirrors the server's serialized row).
class AppNotification {
  final int id;
  final String type; // new_tournament | registration_started | registration_closed | match_schedule_change | tomorrow_match
  final String title;
  final String message;
  final int? tournamentId;
  final int? matchId;
  final String actionType; // view_tournament | register | view_match
  final String actionTarget; // /tournaments/{id} | /tournaments/{id}/register | /matches/{id}
  final String? imageUrl;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final DateTime? readAt;
  bool isRead;

  AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    this.tournamentId,
    this.matchId,
    required this.actionType,
    required this.actionTarget,
    this.imageUrl,
    this.payload = const {},
    required this.createdAt,
    this.readAt,
    required this.isRead,
  });

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: j['id'] as int,
        type: j['notification_type'] as String,
        title: j['title'] as String,
        message: j['message'] as String,
        tournamentId: j['tournament_id'] as int?,
        matchId: j['match_id'] as int?,
        actionType: j['action_type'] as String,
        actionTarget: j['action_target'] as String,
        imageUrl: j['image_url'] as String?,
        payload: Map<String, dynamic>.from((j['payload'] as Map?) ?? const {}),
        createdAt: DateTime.parse(j['created_at'] as String).toUtc(),
        readAt: j['read_at'] == null ? null : DateTime.parse(j['read_at'] as String).toUtc(),
        isRead: j['is_read'] as bool,
      );
}

class NotificationPage {
  final List<AppNotification> items;
  final int? nextCursor;
  final int unreadCount;
  const NotificationPage(this.items, this.nextCursor, this.unreadCount);
}

/// The five preference keys, in display order, with their settings-screen copy.
class PrefSetting {
  final String key, title, description, notificationType;
  const PrefSetting(this.key, this.title, this.description, this.notificationType);
}

const List<PrefSetting> prefSettings = [
  PrefSetting('new_tournaments', 'New Tournament Notifications', 'New tournaments published near you.',
      'new_tournament'),
  PrefSetting('registration_started', 'Registration Started', 'When registration opens for a tournament.',
      'registration_started'),
  PrefSetting('registration_closed', 'Registration Closed', 'When registration closes for your tournaments.',
      'registration_closed'),
  PrefSetting('match_schedule_changes', 'Match Schedule Changes', 'When a match date or time changes.',
      'match_schedule_change'),
  PrefSetting('tomorrow_matches', "Tomorrow's Match Reminder", 'A reminder the day before your match.',
      'tomorrow_match'),
];

/// Category label shown under each card title.
const Map<String, String> categoryLabels = {
  'new_tournament': 'New tournament',
  'registration_started': 'Registration started',
  'registration_closed': 'Registration closed',
  'match_schedule_change': 'Match rescheduled',
  'tomorrow_match': "Tomorrow's match",
};

/// Label of each card's action button.
const Map<String, String> actionLabels = {
  'view_tournament': 'View Tournament',
  'register': 'Register Now',
  'view_match': 'View Match',
};
