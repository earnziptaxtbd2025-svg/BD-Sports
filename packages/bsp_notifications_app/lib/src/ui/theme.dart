import 'package:flutter/material.dart';

/// Colours taken from the original web UI's CSS variables.
class BspColors {
  static const bg = Color(0xFF0A1330);
  static const card = Color(0xFF111C40);
  static const card2 = Color(0xFF16244D);
  static const text = Color(0xFFEAF0FF);
  static const muted = Color(0xFF9FB0D6);
  static const green = Color(0xFF39FF88);
  static const blue = Color(0xFF2FA8FF);
  static const line = Color(0xFF233463);
  static const danger = Color(0xFFFF6B81);
  static const iconBg = Color(0xFF0C1838);
  static const bodyText = Color(0xFFCDD8F3);
  static const onGreen = Color(0xFF04210F);
  static const onBlue = Color(0xFF021A30);
}

ThemeData bspTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: BspColors.bg,
    colorScheme: base.colorScheme.copyWith(
      primary: BspColors.green,
      onPrimary: BspColors.onGreen,
      secondary: BspColors.blue,
      surface: BspColors.card,
      error: BspColors.danger,
    ),
    textTheme: base.textTheme.apply(bodyColor: BspColors.text, displayColor: BspColors.text),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: BspColors.card2,
      contentTextStyle: TextStyle(color: BspColors.text),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

/// Material icon for each notification category (replaces the inline SVGs).
IconData iconForType(String type) {
  switch (type) {
    case 'new_tournament':
      return Icons.emoji_events_outlined;
    case 'registration_started':
      return Icons.how_to_reg_outlined;
    case 'registration_closed':
      return Icons.lock_outline;
    case 'match_schedule_change':
      return Icons.event_repeat_outlined;
    case 'tomorrow_match':
      return Icons.schedule;
    default:
      return Icons.notifications_none;
  }
}
