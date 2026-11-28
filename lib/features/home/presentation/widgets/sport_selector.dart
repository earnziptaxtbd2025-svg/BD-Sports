import 'package:flutter/material.dart';

import '../../domain/sport.dart';
import '../l10n/home_strings.dart';
import '../theme/home_tokens.dart';

IconData _filterIcon(SportFilter filter) {
  switch (filter) {
    case SportFilter.all:
      return Icons.sports_rounded;
    case SportFilter.football:
      return Icons.sports_soccer;
    case SportFilter.cricket:
      return Icons.sports_cricket;
  }
}

/// All / Football / Cricket selector with a lightweight selection animation.
class SportSelector extends StatelessWidget {
  const SportSelector({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final SportFilter selected;
  final ValueChanged<SportFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(HomeSpacing.l, HomeSpacing.l, HomeSpacing.l, 0),
      child: Row(
        children: <Widget>[
          for (final filter in SportFilter.values) ...<Widget>[
            if (filter != SportFilter.values.first)
              const SizedBox(width: HomeSpacing.s),
            Expanded(
              child: _SportChip(
                key: Key('home.sport.${filter.name}'),
                filter: filter,
                selected: filter == selected,
                onTap: () => onSelected(filter),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SportChip extends StatelessWidget {
  const _SportChip({
    super.key,
    required this.filter,
    required this.selected,
    required this.onTap,
  });

  final SportFilter filter;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = HomeStrings.of(context);
    final label = s.sportFilterLabel(filter);
    final foreground = selected ? HomeColors.onAccent : HomeColors.textPrimary;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(
              horizontal: HomeSpacing.s,
              vertical: HomeSpacing.s,
            ),
            decoration: BoxDecoration(
              color: selected ? HomeColors.accent : HomeColors.card,
              borderRadius: BorderRadius.circular(HomeRadius.pill),
              border: Border.all(
                color: selected ? HomeColors.accent : HomeColors.border,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(_filterIcon(filter), size: 18, color: foreground),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HomeText.button.copyWith(color: foreground),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
