import 'package:flutter/material.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';

/// Search input with focus animation, clear button and loading spinner.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.initialText,
    required this.isLoading,
    required this.onChanged,
    required this.onSubmitted,
    required this.onCleared,
  });

  final String initialText;
  final bool isLoading;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmitted;
  final VoidCallback onCleared;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialText);
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_rebuild);
    _controller.addListener(_rebuild);
  }

  void _rebuild() => setState(() {});

  @override
  void dispose() {
    _focus
      ..removeListener(_rebuild)
      ..dispose();
    _controller
      ..removeListener(_rebuild)
      ..dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    widget.onCleared();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = context.s;
    final focused = _focus.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      constraints: const BoxConstraints(minHeight: AppSpacing.minTap),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: AppRadius.pillAll,
        border: Border.all(color: focused ? p.accent : p.border),
        boxShadow: focused && p.glowStrength > 0
            ? [
                BoxShadow(
                  color: p.accent.withAlpha((60 * p.glowStrength).round()),
                  blurRadius: 12,
                ),
              ]
            : const [],
      ),
      child: Row(
        children: [
          const SizedBox(width: AppSpacing.lg),
          Icon(Icons.search, color: focused ? p.accent : p.textMuted),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focus,
              textInputAction: TextInputAction.search,
              maxLength: 80,
              onChanged: widget.onChanged,
              onSubmitted: (_) => widget.onSubmitted(),
              style: context.appText.body.copyWith(color: p.textPrimary),
              cursorColor: p.accent,
              decoration: InputDecoration(
                hintText: s.srPlaceholder,
                hintStyle: context.appText.body.copyWith(color: p.textMuted),
                hintMaxLines: 1,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                counterText: '',
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(vertical: AppSpacing.md),
              ),
            ),
          ),
          if (widget.isLoading)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: p.accent,
                ),
              ),
            )
          else if (_controller.text.isNotEmpty)
            IconButton(
              tooltip: s.srClearSearch,
              onPressed: _clear,
              icon: Icon(Icons.close, color: p.textSecondary),
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTap,
                minHeight: AppSpacing.minTap,
              ),
            )
          else
            const SizedBox(width: AppSpacing.lg),
        ],
      ),
    );
  }
}
