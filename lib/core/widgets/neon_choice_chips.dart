import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_effects.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// One choice of [NeonChoiceChips] or [NeonMultiChips].
class NeonChoice<T> {
  const NeonChoice(this.value, this.label, {this.icon});

  final T value;
  final String label;
  final IconData? icon;
}

/// Label above a group of pill choices. Shared by the two chip groups below.
class _ChipGroup extends StatelessWidget {
  const _ChipGroup({
    required this.label,
    required this.isRequired,
    required this.children,
  });

  final String? label;
  final bool isRequired;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = context.palette;
    final AppText t = context.appText;
    final String? title = label;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.sm,
              bottom: AppSpacing.xs + 2,
            ),
            child: Text.rich(
              TextSpan(
                text: title,
                style: t.caption.copyWith(
                  color: p.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
                children: <InlineSpan>[
                  if (isRequired)
                    TextSpan(text: ' *', style: TextStyle(color: p.danger)),
                ],
              ),
            ),
          ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: children,
        ),
      ],
    );
  }
}

/// A group of pill choices where exactly one is chosen (for example Football or
/// Cricket, or T10, T20 and ODI). The chosen pill glows green.
class NeonChoiceChips<T> extends StatelessWidget {
  const NeonChoiceChips({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.label,
    this.isRequired = false,
  });

  final List<NeonChoice<T>> items;
  final T value;
  final ValueChanged<T> onChanged;
  final String? label;
  final bool isRequired;

  @override
  Widget build(BuildContext context) {
    return _ChipGroup(
      label: label,
      isRequired: isRequired,
      children: <Widget>[
        for (final NeonChoice<T> item in items)
          _ChipPill(
            label: item.label,
            icon: item.icon,
            selected: item.value == value,
            onTap: () => onChanged(item.value),
          ),
      ],
    );
  }
}

/// A group of pill choices where any number can be chosen (for example the awards).
class NeonMultiChips<T> extends StatelessWidget {
  const NeonMultiChips({
    super.key,
    required this.items,
    required this.values,
    required this.onChanged,
    this.label,
  });

  final List<NeonChoice<T>> items;
  final Set<T> values;

  /// Called with the new set of chosen values.
  final ValueChanged<Set<T>> onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return _ChipGroup(
      label: label,
      isRequired: false,
      children: <Widget>[
        for (final NeonChoice<T> item in items)
          _ChipPill(
            label: item.label,
            icon: item.icon,
            selected: values.contains(item.value),
            onTap: () {
              final Set<T> next = <T>{...values};
              if (!next.remove(item.value)) {
                next.add(item.value);
              }
              onChanged(next);
            },
          ),
      ],
    );
  }
}

class _ChipPill extends StatelessWidget {
  const _ChipPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = context.palette;
    final Color fg = selected ? AppColors.textPrimary : p.textPrimary;
    final IconData? leading = icon;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: selected ? AppEffects.buttonGreen : null,
          color: selected ? null : p.surface,
          borderRadius: AppRadius.pillAll,
          border: Border.all(
            color: selected ? AppColors.borderGreen : p.border,
          ),
          boxShadow: selected
              ? AppEffects.glow(AppColors.neonGreen, strength: 0.5 * p.glowStrength)
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: AppRadius.pillAll,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSpacing.minTap),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (leading != null) ...<Widget>[
                      Icon(leading, size: 20, color: fg),
                      const SizedBox(width: AppSpacing.sm),
                    ],
                    Text(
                      label,
                      style: context.appText.button.copyWith(color: fg),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
