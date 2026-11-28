/// Timestamps are stored as UTC ISO-8601 'YYYY-MM-DDTHH:MM:SSZ'; shown in the tournament's timezone.
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

const String defaultTz = 'Asia/Dhaka';

bool _tzReady = false;
void _ensureTz() {
  if (!_tzReady) {
    tzdata.initializeTimeZones();
    _tzReady = true;
  }
}

DateTime utcnow() => DateTime.now().toUtc();

String _p(int n, [int w = 2]) => n.toString().padLeft(w, '0');

String iso(DateTime dt) {
  final u = dt.toUtc();
  return '${_p(u.year, 4)}-${_p(u.month)}-${_p(u.day)}T${_p(u.hour)}:${_p(u.minute)}:${_p(u.second)}Z';
}

final RegExp _isoRe = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}):(\d{2})(?::(\d{2})(?:\.\d+)?)?(Z|z|[+-]\d{2}(?::?\d{2})?)$');

/// Parse an ISO string that carries an explicit offset; naive values are rejected (FormatException).
DateTime parseUtc(String s) {
  final m = _isoRe.firstMatch(s);
  if (m == null) {
    throw FormatException('timestamp must be ISO-8601 and include a UTC offset', s);
  }
  final y = int.parse(m.group(1)!), mo = int.parse(m.group(2)!), d = int.parse(m.group(3)!);
  final h = int.parse(m.group(4)!), mi = int.parse(m.group(5)!);
  final sec = m.group(6) == null ? 0 : int.parse(m.group(6)!);
  final cal = DateTime.utc(y, mo, d);
  if (mo < 1 || mo > 12 || cal.month != mo || cal.day != d || h > 23 || mi > 59 || sec > 59) {
    throw FormatException('invalid date or time', s);
  }
  return DateTime.parse(s).toUtc();
}

tz.Location tzinfo(String? name) {
  _ensureTz();
  try {
    return tz.getLocation((name == null || name.isEmpty) ? defaultTz : name);
  } catch (_) {
    return tz.getLocation(defaultTz);
  }
}

/// The instant [utc] expressed in the given timezone (invalid names fall back to Asia/Dhaka).
tz.TZDateTime localTime(DateTime utc, String? tzName) => tz.TZDateTime.from(utc, tzinfo(tzName));

/// yyyymmdd of the local calendar date.
int dateKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

const List<String> _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October',
  'November', 'December'
];

String fmtLocal(String utcS, String? tzName) {
  final d = localTime(parseUtc(utcS), tzName);
  final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${d.day} ${_months[d.month - 1]} ${d.year}, $h12:${_p(d.minute)} ${d.hour < 12 ? 'AM' : 'PM'}';
}

final RegExp _dateRe = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})');

String fmtDate(String d) {
  final m = _dateRe.firstMatch(d);
  if (m == null) throw FormatException('invalid date', d);
  final y = int.parse(m.group(1)!), mo = int.parse(m.group(2)!), day = int.parse(m.group(3)!);
  final cal = DateTime.utc(y, mo, day);
  if (mo < 1 || mo > 12 || cal.month != mo || cal.day != day) throw FormatException('invalid date', d);
  return '$day ${_months[mo - 1]} $y';
}
