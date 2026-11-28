/// Bangladesh Standard Time helpers.
///
/// Bangladesh is a fixed UTC+6 (it currently observes no DST), so a constant
/// offset is exact and avoids pulling a timezone database into the app.
abstract final class BdTime {
  static const Duration offset = Duration(hours: 6);

  /// Wall-clock Bangladesh time for [instant]. The returned [DateTime] carries
  /// the UTC flag only so its fields can be read without further conversion;
  /// treat it as a Bangladesh local time.
  static DateTime toBd(DateTime instant) => instant.toUtc().add(offset);

  /// The UTC instant at which the Bangladesh calendar day containing
  /// [nowUtc] (shifted by [dayOffset] days) begins.
  static DateTime startOfDayUtc(DateTime nowUtc, {int dayOffset = 0}) {
    final bd = toBd(nowUtc);
    return DateTime.utc(bd.year, bd.month, bd.day + dayOffset).subtract(offset);
  }
}
