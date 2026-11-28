// Shared colors, formatting helpers and small widgets used across the Safety feature.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

// ---------------------------------------------------------------------------
// Colors
// ---------------------------------------------------------------------------
class SafetyColors {
  SafetyColors._();
  static const Color emerald = Color(0xFF059669);
  static const Color emerald50 = Color(0xFFECFDF5);
  static const Color emerald100 = Color(0xFFD1FAE5);
  static const Color emerald700 = Color(0xFF047857);
  static const Color emerald800 = Color(0xFF065F46);
  static const Color red = Color(0xFFDC2626);
  static const Color red50 = Color(0xFFFEF2F2);
  static const Color red100 = Color(0xFFFEE2E2);
  static const Color red700 = Color(0xFFB91C1C);
  static const Color amber = Color(0xFFFBBF24);
  static const Color amber100 = Color(0xFFFEF3C7);
  static const Color amber800 = Color(0xFF92400E);
  static const Color blue = Color(0xFF2563EB);
  static const Color blue100 = Color(0xFFDBEAFE);
  static const Color blue700 = Color(0xFF1D4ED8);
  static const Color orange100 = Color(0xFFFFEDD5);
  static const Color orange700 = Color(0xFFC2410C);
  static const Color yellow50 = Color(0xFFFEFCE8);
  static const Color grey = Color(0xFF6B7280);
  static const Color grey100 = Color(0xFFF3F4F6);
  static const Color grey200 = Color(0xFFE5E7EB);
  static const Color grey300 = Color(0xFFD1D5DB);
  static const Color grey700 = Color(0xFF374151);
  static const Color grey800 = Color(0xFF1F2937);
  static const Color skeleton = Color(0x26808080);
}

// ---------------------------------------------------------------------------
// Date formatting (bn locale). Call `initSafetyLocale()` once in main().
// If you forget, dates still show (ISO style) instead of crashing.
// ---------------------------------------------------------------------------
Future<void> initSafetyLocale() => initializeDateFormatting('bn');

String _two(int n) => n.toString().padLeft(2, '0');

String _isoDate(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

/// e.g. "২৪ নভেম্বর, ২০২৬" (like toLocaleDateString with month: short)
String fmtDate(DateTime d) {
  final l = d.toLocal();
  try {
    return DateFormat.yMMMd('bn').format(l);
  } catch (_) {
    return _isoDate(l);
  }
}

/// numeric date, e.g. "২৪/১১/২০২৬"
String fmtDateShort(DateTime d) {
  final l = d.toLocal();
  try {
    return DateFormat.yMd('bn').format(l);
  } catch (_) {
    return _isoDate(l);
  }
}

String fmtDateTime(DateTime d) {
  final l = d.toLocal();
  try {
    return DateFormat.yMd('bn').add_jm().format(l);
  } catch (_) {
    return '${_isoDate(l)} ${_two(l.hour)}:${_two(l.minute)}';
  }
}

/// yyyy-MM-dd (used for the date filter buttons)
String fmtInputDate(DateTime d) => _isoDate(d);

// ---------------------------------------------------------------------------
// Dialogs
// ---------------------------------------------------------------------------
Future<bool> confirmDialog(BuildContext context, String message) async {
  final bool? r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Text(message),
      actions: <Widget>[
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('বাতিল')),
        TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('ঠিক আছে')),
      ],
    ),
  );
  return r ?? false;
}

// ---------------------------------------------------------------------------
// Small widgets
// ---------------------------------------------------------------------------
class SafetySkeleton extends StatelessWidget {
  const SafetySkeleton({super.key, this.height = 40});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'লোড হচ্ছে',
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: SafetyColors.skeleton,
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}

class SafetyErrorBanner extends StatelessWidget {
  const SafetyErrorBanner({
    super.key,
    required this.message,
    this.onRetry,
    this.retryLabel = 'আবার চেষ্টা করুন',
  });

  final String message;
  final VoidCallback? onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: SafetyColors.red50,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text(message, style: const TextStyle(color: SafetyColors.red700, fontSize: 14)),
            if (onRetry != null)
              TextButton(
                onPressed: onRetry,
                child: Text(retryLabel),
              ),
          ],
        ),
      ),
    );
  }
}

class SafetyPill extends StatelessWidget {
  const SafetyPill(this.text, {super.key, this.background = SafetyColors.grey100, this.foreground = SafetyColors.grey800});

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(4)),
      child: Text(text, style: TextStyle(fontSize: 12, color: foreground)),
    );
  }
}

class SafetyBlock extends StatelessWidget {
  const SafetyBlock({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title.toUpperCase(),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: SafetyColors.grey),
          ),
          const SizedBox(height: 4),
          child,
        ],
      ),
    );
  }
}

class SafetyPager extends StatelessWidget {
  const SafetyPager({
    super.key,
    required this.page,
    required this.total,
    required this.pageSize,
    required this.onPrev,
    required this.onNext,
  });

  final int page;
  final int total;
  final int pageSize;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final from = total == 0 ? 0 : page * pageSize + 1;
    final to = math.min((page + 1) * pageSize, total);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        OutlinedButton(
          key: const Key('pager-prev'),
          onPressed: page == 0 ? null : onPrev,
          child: const Text('আগের'),
        ),
        Text('$from–$to / $total', style: const TextStyle(fontSize: 14)),
        OutlinedButton(
          key: const Key('pager-next'),
          onPressed: (page + 1) * pageSize >= total ? null : onNext,
          child: const Text('পরের'),
        ),
      ],
    );
  }
}

/// A dropdown whose first item is "label: সব" with value ''.
class SafetyDropdown extends StatelessWidget {
  const SafetyDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.allLabel,
    this.includeAll = true,
  });

  final String label;
  final String value;
  final List<MapEntry<String, String>> options;
  final ValueChanged<String> onChanged;
  final String? allLabel;

  /// When false there is no "all" (value '') item; [value] must then be one of [options].
  final bool includeAll;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      container: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).dividerColor),
          borderRadius: BorderRadius.circular(8),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            isExpanded: true,
            value: value,
            items: <DropdownMenuItem<String>>[
              if (includeAll)
                DropdownMenuItem<String>(
                  value: '',
                  child: Text(allLabel ?? '$label: সব', overflow: TextOverflow.ellipsis),
                ),
              for (final o in options)
                DropdownMenuItem<String>(
                  value: o.key,
                  child: Text(o.value, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => onChanged(v ?? ''),
          ),
        ),
      ),
    );
  }
}
