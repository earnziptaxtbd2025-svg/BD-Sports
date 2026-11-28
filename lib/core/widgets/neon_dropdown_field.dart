import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'neon_picker_tile.dart';

/// Choice field in the style of [NeonTextField]. Tapping it opens a list from the
/// bottom of the screen, which is easy to use on a phone.
///
/// - [clearLabel]: adds a first row that clears the choice.
/// - A search box is shown when the list is long (more than 12 rows), or when
///   [searchable] is true.
class NeonDropdownField<T> extends StatelessWidget {
  const NeonDropdownField({
    super.key,
    required this.label,
    required this.items,
    required this.onChanged,
    this.value,
    this.hint,
    this.prefixIcon,
    this.clearLabel,
    this.searchable,
    this.enabled = true,
    this.isRequired = false,
  });

  final String label;
  final T? value;
  final String? hint;
  final IconData? prefixIcon;
  final String? clearLabel;
  final bool? searchable;
  final bool enabled;
  final bool isRequired;

  /// The choices: value and the text shown for it.
  final List<(T, String)> items;
  final ValueChanged<T?> onChanged;

  String? get _selectedText {
    for (final (T, String) item in items) {
      if (item.$1 == value) {
        return item.$2;
      }
    }
    return null;
  }

  Future<void> _open(BuildContext context) async {
    final AppPalette p = context.palette;

    final _Pick<T>? picked = await showModalBottomSheet<_Pick<T>>(
      context: context,
      backgroundColor: p.surface,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (BuildContext sheetContext) => _PickSheet<T>(
        label: label,
        items: items,
        value: value,
        clearLabel: clearLabel,
        searchable: searchable ?? items.length > 12,
      ),
    );

    if (picked != null) {
      onChanged(picked.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    return NeonPickerTile(
      label: label,
      text: _selectedText,
      hint: hint,
      prefixIcon: prefixIcon,
      enabled: enabled,
      isRequired: isRequired,
      onTap: () => _open(context),
    );
  }
}

/// What the list returns. A wrapper, so "chose nothing" and "closed the list" differ.
class _Pick<T> {
  const _Pick(this.value);

  final T? value;
}

class _PickSheet<T> extends StatefulWidget {
  const _PickSheet({
    required this.label,
    required this.items,
    required this.value,
    required this.clearLabel,
    required this.searchable,
  });

  final String label;
  final List<(T, String)> items;
  final T? value;
  final String? clearLabel;
  final bool searchable;

  @override
  State<_PickSheet<T>> createState() => _PickSheetState<T>();
}

class _PickSheetState<T> extends State<_PickSheet<T>> {
  final TextEditingController _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<(T, String)> get _visible {
    final String q = _query.text.trim().toLowerCase();
    if (q.isEmpty) {
      return widget.items;
    }
    return <(T, String)>[
      for (final (T, String) item in widget.items)
        if (item.$2.toLowerCase().contains(q)) item,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final AppPalette p = context.palette;
    final AppText t = context.appText;
    final s = context.s;
    final String? clear = widget.clearLabel;
    final List<(T, String)> visible = _visible;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.75,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.lg,
                AppSpacing.xl,
                AppSpacing.md,
              ),
              child: Text(widget.label, style: t.heading),
            ),
            if (widget.searchable)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: TextField(
                  controller: _query,
                  onChanged: (_) => setState(() {}),
                  style: t.body,
                  cursorColor: p.accent,
                  decoration: InputDecoration(
                    hintText: s.locSearchHint,
                    hintStyle: t.body.copyWith(color: p.textMuted),
                    prefixIcon: Icon(Icons.search, color: p.textSecondary),
                    filled: true,
                    fillColor: p.bgBase,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.md,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: AppRadius.pillAll,
                      borderSide: BorderSide(color: p.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppRadius.pillAll,
                      borderSide: BorderSide(color: p.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: AppRadius.pillAll,
                      borderSide: BorderSide(color: p.accent, width: 1.5),
                    ),
                  ),
                ),
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                children: <Widget>[
                  if (clear != null)
                    ListTile(
                      title: Text(clear, style: t.body.copyWith(color: p.textSecondary)),
                      trailing: widget.value == null
                          ? Icon(Icons.check_circle, color: p.accent)
                          : null,
                      onTap: () => Navigator.of(context).pop(_Pick<T>(null)),
                    ),
                  if (visible.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Text(
                        s.locNoResults,
                        textAlign: TextAlign.center,
                        style: t.caption,
                      ),
                    ),
                  for (final (T, String) item in visible)
                    ListTile(
                      title: Text(item.$2, style: t.body),
                      trailing: item.$1 == widget.value
                          ? Icon(Icons.check_circle, color: p.accent)
                          : null,
                      onTap: () => Navigator.of(context).pop(_Pick<T>(item.$1)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
