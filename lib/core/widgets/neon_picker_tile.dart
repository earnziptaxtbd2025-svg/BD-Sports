import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// The look of a choice field: label above, rounded outline, the chosen text (or a
/// hint) and an arrow. Tapping it runs [onTap]. Used by [NeonDropdownField] and by the
/// location field.
class NeonPickerTile extends StatelessWidget {
  const NeonPickerTile({
    super.key,
    required this.label,
    required this.onTap,
    this.text,
    this.hint,
    this.prefixIcon,
    this.enabled = true,
    this.isRequired = false,
  });

  final String label;
  final VoidCallback onTap;

  /// The chosen text. Empty or null shows the [hint].
  final String? text;
  final String? hint;
  final IconData? prefixIcon;
  final bool enabled;
  final bool isRequired;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = context.palette;
    final AppText t = context.appText;
    final IconData? prefix = prefixIcon;
    final String chosen = (text ?? '').trim();
    final bool hasChoice = chosen.isNotEmpty;

    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.sm,
              bottom: AppSpacing.xs + 2,
            ),
            child: Text.rich(
              TextSpan(
                text: label,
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
          Semantics(
            button: true,
            enabled: enabled,
            label: label,
            value: hasChoice ? chosen : hint,
            excludeSemantics: true,
            onTap: enabled ? onTap : null,
            child: Material(
              color: p.surface,
              shape: StadiumBorder(side: BorderSide(color: p.border)),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: enabled ? onTap : null,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppSpacing.minTap),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.sm,
                    ),
                    child: Row(
                      children: <Widget>[
                        if (prefix != null) ...<Widget>[
                          Icon(prefix, color: p.textSecondary, size: 22),
                          const SizedBox(width: AppSpacing.md),
                        ],
                        Expanded(
                          child: Text(
                            hasChoice ? chosen : (hint ?? ''),
                            style: t.body.copyWith(
                              color: hasChoice ? p.textPrimary : p.textMuted,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Icon(Icons.keyboard_arrow_down, color: p.textSecondary),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
