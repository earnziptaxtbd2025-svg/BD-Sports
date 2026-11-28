import 'package:flutter/widgets.dart';

import '../../../core/l10n/app_strings.dart';
import '../domain/search_filters.dart';

bool isBangla(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'bn';

const String _bnDigits = '০১২৩৪৫৬৭৮৯';

/// Bangla digits when the app is in Bangla.
String localizeDigits(String input, {required bool bangla}) {
  if (!bangla) return input;
  final b = StringBuffer();
  for (final unit in input.codeUnits) {
    final ch = String.fromCharCode(unit);
    final d = '0123456789'.indexOf(ch);
    b.write(d >= 0 ? _bnDigits[d] : ch);
  }
  return b.toString();
}

/// Reads ASCII and Bangla digits. Null when there is no number.
int? parseAmount(String input) {
  final b = StringBuffer();
  for (final unit in input.codeUnits) {
    final ch = String.fromCharCode(unit);
    final bn = _bnDigits.indexOf(ch);
    b.write(bn >= 0 ? '$bn' : ch);
  }
  final n = int.tryParse(b.toString().trim());
  if (n == null || n < 0) return null;
  return n > 999999999 ? 999999999 : n;
}

String _two(int n) => n.toString().padLeft(2, '0');

String formatDate(DateTime d, {required bool bangla}) => localizeDigits(
      '${_two(d.day)}/${_two(d.month)}/${d.year}',
      bangla: bangla,
    );

/// 1250000 -> 12,50,000 style is not needed; plain thousands groups.
String formatAmount(num value, {required bool bangla}) {
  final digits = value.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) b.write(',');
    b.write(digits[i]);
  }
  return localizeDigits(b.toString(), bangla: bangla);
}

String levelLabel(AppStrings s, LocationLevel level) => switch (level) {
      LocationLevel.division => s.srDivision,
      LocationLevel.district => s.srDistrict,
      LocationLevel.upazila => s.srUpazila,
      LocationLevel.union => s.srUnion,
      LocationLevel.village => s.srVillage,
    };

String formatLabel(AppStrings s, TournamentFormat f) => switch (f) {
      TournamentFormat.knockout => s.srFormatKnockout,
      TournamentFormat.league => s.srFormatLeague,
      TournamentFormat.groupStage => s.srFormatGroup,
      TournamentFormat.groupKnockout => s.srFormatGroupKnockout,
      TournamentFormat.doubleElimination => s.srFormatDouble,
      TournamentFormat.other => s.srFormatOther,
    };

String sportLabel(AppStrings s, SearchSport sport) => switch (sport) {
      SearchSport.football => s.srFootball,
      SearchSport.cricket => s.srCricket,
    };

String statusGroupLabel(AppStrings s, StatusGroup g) => switch (g) {
      StatusGroup.upcoming => s.srUpcoming,
      StatusGroup.ongoing => s.srOngoing,
      StatusGroup.completed => s.srCompleted,
    };

/// Text of one filter chip.
String filterTokenLabel(
  BuildContext context,
  FilterToken t,
  SearchFilters f,
) {
  final s = context.s;
  final bn = isBangla(context);
  switch (t.kind) {
    case FilterKind.sport:
      return sportLabel(s, t.value as SearchSport);
    case FilterKind.status:
      return statusGroupLabel(s, t.value as StatusGroup);
    case FilterKind.fee:
      return (t.value as FeeFilter) == FeeFilter.free ? s.srFree : s.srPaid;
    case FilterKind.format:
      return formatLabel(s, t.value as TournamentFormat);
    case FilterKind.prize:
      return (t.value as PrizeFilter) == PrizeFilter.available
          ? s.srPrizeAvailable
          : s.srPrizeNone;
    case FilterKind.minPrize:
      return s.srPrizeFrom(formatAmount(f.minPrize ?? 0, bangla: bn));
    case FilterKind.maxPrize:
      return s.srPrizeUpTo(formatAmount(f.maxPrize ?? 0, bangla: bn));
    case FilterKind.startDate:
      return s.srDateFrom(formatDate(f.startDate!, bangla: bn));
    case FilterKind.endDate:
      return s.srDateUntil(formatDate(f.endDate!, bangla: bn));
    case FilterKind.location:
      final level = t.value as LocationLevel;
      return f.location[level]?.label(bangla: bn) ?? levelLabel(s, level);
  }
}
