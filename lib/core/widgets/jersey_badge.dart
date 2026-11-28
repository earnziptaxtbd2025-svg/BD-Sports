import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../theme/app_palette.dart';
import '../theme/app_text_styles.dart';

/// Round badge with the jersey number.
class JerseyBadge extends StatelessWidget {
  const JerseyBadge({super.key, required this.number, this.size = 36});

  final int number;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      label: '${context.s.trJersey} $number',
      child: ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.surfaceRaised,
            border: Border.all(color: p.accent),
          ),
          child: Text(
            '$number',
            style: context.appText.tableNumber.copyWith(color: p.textPrimary),
          ),
        ),
      ),
    );
  }
}
