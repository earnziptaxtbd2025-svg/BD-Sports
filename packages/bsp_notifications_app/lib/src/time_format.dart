/// Display helpers - the UI always shows Asia/Dhaka (UTC+6, no DST), like the original web UI.
const Duration dhakaOffset = Duration(hours: 6);

const List<String> _monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];

DateTime _dhaka(DateTime utc) => utc.toUtc().add(dhakaOffset);

int _dayKey(DateTime dhaka) => dhaka.year * 10000 + dhaka.month * 100 + dhaka.day;

/// "Today" | "Yesterday" | "Earlier" section a notification belongs to.
String dayGroup(DateTime createdAtUtc, DateTime nowUtc) {
  final k = _dayKey(_dhaka(createdAtUtc));
  if (k == _dayKey(_dhaka(nowUtc))) return 'Today';
  if (k == _dayKey(_dhaka(nowUtc.subtract(const Duration(days: 1))))) return 'Yesterday';
  return 'Earlier';
}

/// e.g. "26 Nov, 3:00 PM"
String whenLabel(DateTime utc) {
  final d = _dhaka(utc);
  final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final mm = d.minute.toString().padLeft(2, '0');
  return '${d.day} ${_monthsShort[d.month - 1]}, $h12:$mm ${d.hour < 12 ? 'AM' : 'PM'}';
}
