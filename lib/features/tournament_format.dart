import 'package:flutter/widgets.dart';

String _two(int n) => n.toString().padLeft(2, '0');

String _digits(String s, bool bangla) {
  if (!bangla) return s;
  const bn = '০১২৩৪৫৬৭৮৯';
  return s.split('').map((c) {
    final i = '0123456789'.indexOf(c);
    return i >= 0 ? bn[i] : c;
  }).join();
}

/// "dd/mm/yyyy" or "dd/mm/yyyy - dd/mm/yyyy" in the app language digits.
String dateRangeText(BuildContext context, DateTime? from, DateTime? to) {
  final bangla = Localizations.localeOf(context).languageCode == 'bn';
  String f(DateTime d) {
    final l = d.toLocal();
    return _digits('${_two(l.day)}/${_two(l.month)}/${l.year}', bangla);
  }

  if (from == null) return '';
  if (to == null || to == from) return f(from);
  return '${f(from)} - ${f(to)}';
}
