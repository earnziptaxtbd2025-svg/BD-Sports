import 'package:bsp_knockout_core/bsp_knockout_core.dart';

/// Only http(s) image URLs are rendered.
String? safeUrl(String? url) => url != null && RegExp(r'^https?://', caseSensitive: false).hasMatch(url) ? url : null;

/// Up to two initials, e.g. "Dhaka Abahani" -> "DA".
String initials(String? name) {
  final words = (name ?? '').trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2);
  final out = words.map((w) => String.fromCharCode(w.runes.first)).join().toUpperCase();
  return out.isEmpty ? '?' : out;
}

const List<String> _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "26 Nov 2026, 16:00" in Asia/Dhaka (UTC+6, no DST).
String fmtTime(String? iso) {
  final d = iso == null ? null : DateTime.tryParse(iso);
  if (d == null) return '';
  final x = d.toUtc().add(const Duration(hours: 6));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${x.day} ${_months[x.month - 1]} ${x.year}, ${two(x.hour)}:${two(x.minute)}';
}

/// "QUARTER_FINAL" -> "Quarter-Final"; unknown types are lower-cased with spaces.
String roundWord(String? type) => roundLabels[type] ?? (type ?? '').replaceAll('_', ' ').toLowerCase();

/// Status badge text.
String statusLabel(String status) => const {'upcoming': 'Upcoming', 'scheduled': 'Scheduled', 'ongoing': 'Live', 'completed': 'Completed'}[status] ?? status;
