import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../location/area_location.dart';
import 'location_picker_sheet.dart';
import 'neon_picker_tile.dart';

/// A field that shows the chosen area on one line ("Village, Union, Upazila, District,
/// Division"). Tapping it opens [LocationPickerSheet].
class LocationPickerField extends StatelessWidget {
  const LocationPickerField({
    super.key,
    required this.value,
    required this.onChanged,
    this.label,
    this.hint,
    this.isRequired = false,
  });

  final AreaLocation? value;

  /// Called with the new area, or null when the person cleared it.
  final ValueChanged<AreaLocation?> onChanged;
  final String? label;
  final String? hint;
  final bool isRequired;

  @override
  Widget build(BuildContext context) {
    final s = context.s;

    return NeonPickerTile(
      label: label ?? s.locationLabel,
      hint: hint ?? s.locationHint,
      text: value?.summary(s.language),
      prefixIcon: Icons.location_on_outlined,
      isRequired: isRequired,
      onTap: () async {
        final result = await LocationPickerSheet.show(context, initial: value);
        if (result != null) {
          onChanged(result.isEmpty ? null : result);
        }
      },
    );
  }
}
