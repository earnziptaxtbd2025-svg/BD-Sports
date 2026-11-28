import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'neon_picker_tile.dart';

/// A date choice in the style of the other fields. Tapping it opens the phone's date
/// picker. It works inside a [Form]: [validator] shows its message under the field.
///
/// Dates are whole days, kept as 12:00 UTC of that day (see `TournamentDates`), so the
/// day never shifts with the time zone. [onChanged] gets the day in that form.
class NeonDateField extends FormField<DateTime> {
  NeonDateField({
    super.key,
    required String label,
    required DateTime? value,
    required ValueChanged<DateTime> onChanged,
    required DateTime firstDate,
    required DateTime lastDate,
    DateTime? initialPickDate,
    String? hint,
    bool isRequired = false,
    VoidCallback? onCleared,
    String? clearLabel,
    super.validator,
  }) : super(
          initialValue: value,
          builder: (FormFieldState<DateTime> state) {
            final BuildContext context = state.context;
            final AppPalette p = context.palette;
            final AppText t = context.appText;
            final DateTime? current = state.value;
            final String? error = state.errorText;

            Future<void> pick() async {
              DateTime initial = current ?? initialPickDate ?? firstDate;
              if (initial.isBefore(firstDate)) {
                initial = firstDate;
              }
              if (initial.isAfter(lastDate)) {
                initial = lastDate;
              }
              final DateTime? picked = await showDatePicker(
                context: context,
                initialDate: initial,
                firstDate: firstDate,
                lastDate: lastDate,
              );
              if (picked == null) {
                return;
              }
              final DateTime day =
                  DateTime.utc(picked.year, picked.month, picked.day, 12);
              state.didChange(day);
              onChanged(day);
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                NeonPickerTile(
                  label: label,
                  hint: hint,
                  text: current == null ? null : context.s.formats.date(current),
                  prefixIcon: Icons.calendar_month_outlined,
                  isRequired: isRequired,
                  onTap: pick,
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(
                      left: AppSpacing.lg,
                      top: AppSpacing.xs + 2,
                    ),
                    child: Text(error, style: t.caption.copyWith(color: p.danger)),
                  ),
                if (current != null && onCleared != null && clearLabel != null)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: () {
                        state.didChange(null);
                        onCleared();
                      },
                      child: Text(clearLabel),
                    ),
                  ),
              ],
            );
          },
        );
}
