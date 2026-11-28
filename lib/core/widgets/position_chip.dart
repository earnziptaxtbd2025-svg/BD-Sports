import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import 'app_badge.dart';

String positionLabel(AppStrings s, String code) => switch (code) {
      'GK' => s.trPosGk,
      'DF' => s.trPosDf,
      'MF' => s.trPosMf,
      'FW' => s.trPosFw,
      'BAT' => s.trPosBat,
      'BOWL' => s.trPosBowl,
      'ALL' => s.trPosAll,
      'WK' => s.trPosWk,
      _ => code,
    };

/// Small chip with the position name.
class PositionChip extends StatelessWidget {
  const PositionChip({super.key, required this.code});

  final String code;

  @override
  Widget build(BuildContext context) => AppBadge(
        label: positionLabel(context.s, code),
        tone: AppBadgeTone.blue,
      );
}
