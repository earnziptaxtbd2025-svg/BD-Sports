import '../l10n/app_formats.dart';

/// Dates of tournaments are whole days. They are kept as 12:00 UTC of that day, so the
/// day is the same in every time zone and in Bangladesh time (UTC+6).
class TournamentDates {
  const TournamentDates._();

  /// The day of [value] (as read on the phone) as a whole-day date.
  static DateTime dateOnly(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day, 12);

  /// Today in Bangladesh.
  static DateTime today([DateTime? now]) =>
      dateOnly(AppFormats.inDhaka(now ?? DateTime.now()));

  static String toText(DateTime value) {
    final String month = value.month.toString().padLeft(2, '0');
    final String day = value.day.toString().padLeft(2, '0');
    return '${value.year.toString().padLeft(4, '0')}-$month-$day';
  }

  /// Reads `2026-12-10`. Returns null for anything else.
  static DateTime? fromText(Object? text) {
    if (text is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) {
      return null;
    }
    final int year = int.parse(text.substring(0, 4));
    final int month = int.parse(text.substring(5, 7));
    final int day = int.parse(text.substring(8, 10));
    if (month < 1 || month > 12 || day < 1 || day > 31) {
      return null;
    }
    final DateTime value = DateTime.utc(year, month, day, 12);
    // 31 February becomes March: not a real date.
    return value.month == month ? value : null;
  }
}
