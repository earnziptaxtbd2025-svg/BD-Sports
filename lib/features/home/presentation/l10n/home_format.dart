import '../../application/bd_time.dart';

/// Locale-aware date/time formatting (Bangladesh time, Bangla digits) with no
/// external dependency.
abstract final class HomeFormat {
  static const List<String> _bnDigits = <String>[
    '০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯', //
  ];

  static const List<String> _enMonths = <String>[
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static const List<String> _bnMonths = <String>[
    'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন', //
    'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
  ];

  /// Converts ASCII digits to Bangla digits when [bangla] is true.
  static String digits(Object value, {required bool bangla}) {
    final text = value.toString();
    if (!bangla) return text;
    final out = StringBuffer();
    for (final unit in text.codeUnits) {
      if (unit >= 0x30 && unit <= 0x39) {
        out.write(_bnDigits[unit - 0x30]);
      } else {
        out.writeCharCode(unit);
      }
    }
    return out.toString();
  }

  /// e.g. `22 Nov 2026` / `২২ নভেম্বর ২০২৬` (Bangladesh calendar date).
  static String date(DateTime instant, {required bool bangla}) {
    final bd = BdTime.toBd(instant);
    final month = bangla ? _bnMonths[bd.month - 1] : _enMonths[bd.month - 1];
    return '${digits(bd.day, bangla: bangla)} $month '
        '${digits(bd.year, bangla: bangla)}';
  }

  /// e.g. `7:30 PM` / `সন্ধ্যা ৭:৩০` (Bangladesh wall-clock time).
  static String time(DateTime instant, {required bool bangla}) {
    final bd = BdTime.toBd(instant);
    final hour12 = bd.hour % 12 == 0 ? 12 : bd.hour % 12;
    final minute = bd.minute.toString().padLeft(2, '0');
    if (!bangla) {
      return '$hour12:$minute ${bd.hour < 12 ? 'AM' : 'PM'}';
    }
    return '${_bnPeriod(bd.hour)} ${digits('$hour12:$minute', bangla: true)}';
  }

  static String _bnPeriod(int hour) {
    if (hour < 4) return 'রাত';
    if (hour < 6) return 'ভোর';
    if (hour < 12) return 'সকাল';
    if (hour < 15) return 'দুপুর';
    if (hour < 18) return 'বিকেল';
    if (hour < 20) return 'সন্ধ্যা';
    return 'রাত';
  }
}
