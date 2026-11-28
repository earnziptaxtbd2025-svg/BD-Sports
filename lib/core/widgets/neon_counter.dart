import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// A number with a minus and a plus button (for example "20 overs" or the smallest
/// squad). Big buttons, so it is easy to use with a thumb.
class NeonCounter extends StatelessWidget {
  const NeonCounter({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.unit,
    this.step = 1,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final int step;
  final ValueChanged<int> onChanged;

  /// Word shown after the number, for example "overs".
  final String? unit;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = context.palette;
    final AppText t = context.appText;
    final formats = context.s.formats;
    final String? suffix = unit;
    final String shown =
        suffix == null ? formats.number(value) : '${formats.number(value)} $suffix';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.sm,
            bottom: AppSpacing.xs + 2,
          ),
          child: Text(
            label,
            style: t.caption.copyWith(
              color: p.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: AppRadius.pillAll,
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: <Widget>[
              _RoundButton(
                icon: Icons.remove,
                tooltip: '-',
                onPressed: value - step >= min ? () => onChanged(value - step) : null,
              ),
              Expanded(
                child: Text(
                  shown,
                  textAlign: TextAlign.center,
                  style: t.heading,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              _RoundButton(
                icon: Icons.add,
                tooltip: '+',
                onPressed: value + step <= max ? () => onChanged(value + step) : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = context.palette;

    return IconButton(
      icon: Icon(icon),
      tooltip: tooltip,
      color: p.accent,
      disabledColor: p.textMuted,
      iconSize: 24,
      constraints: const BoxConstraints(
        minWidth: AppSpacing.minTap,
        minHeight: AppSpacing.minTap,
      ),
      onPressed: onPressed,
    );
  }
}
