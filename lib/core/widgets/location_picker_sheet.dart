import 'package:flutter/material.dart';

import '../auth/division.dart';
import '../l10n/app_strings.dart';
import '../location/area_location.dart';
import '../location/district.dart';
import '../security/input_validators.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'neon_button.dart';
import 'neon_dropdown_field.dart';
import 'neon_tab_bar.dart';
import 'neon_text_field.dart';

/// The location screen, opened from the bottom of the screen.
///
/// The person chooses the division and the district from lists, then chooses whether the
/// address is in a **village** or in a **city or town**, and types the rest:
/// - Village: upazila, union, village.
/// - City or town: city, thana, ward, area, road, house number.
/// - Both: extra details (for example "near the mosque").
///
/// Choosing a district also fills in its division. Returns the [AreaLocation] (an empty
/// one when the person tapped Clear), or null when the screen was closed.
class LocationPickerSheet extends StatefulWidget {
  const LocationPickerSheet({super.key, this.initial});

  final AreaLocation? initial;

  static Future<AreaLocation?> show(BuildContext context, {AreaLocation? initial}) {
    return showModalBottomSheet<AreaLocation>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.palette.bgBase,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (BuildContext sheetContext) => LocationPickerSheet(initial: initial),
    );
  }

  @override
  State<LocationPickerSheet> createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<LocationPickerSheet> {
  Division? _division;
  District? _district;
  AreaKind _kind = AreaKind.village;

  late final TextEditingController _upazila;
  late final TextEditingController _union;
  late final TextEditingController _village;
  late final TextEditingController _city;
  late final TextEditingController _thana;
  late final TextEditingController _ward;
  late final TextEditingController _area;
  late final TextEditingController _road;
  late final TextEditingController _house;
  late final TextEditingController _details;

  @override
  void initState() {
    super.initState();
    final start = widget.initial ?? const AreaLocation();
    _division = start.division;
    _district = start.district;
    _kind = start.kind;
    _upazila = TextEditingController(text: start.upazila);
    _union = TextEditingController(text: start.union);
    _village = TextEditingController(text: start.village);
    _city = TextEditingController(text: start.city);
    _thana = TextEditingController(text: start.thana);
    _ward = TextEditingController(text: start.ward);
    _area = TextEditingController(text: start.area);
    _road = TextEditingController(text: start.road);
    _house = TextEditingController(text: start.house);
    _details = TextEditingController(text: start.details);
  }

  @override
  void dispose() {
    for (final controller in <TextEditingController>[
      _upazila,
      _union,
      _village,
      _city,
      _thana,
      _ward,
      _area,
      _road,
      _house,
      _details,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _chooseDivision(Division? value) {
    if (value == _division) {
      return;
    }
    setState(() {
      _division = value;
      // A district of another division does not stay.
      if (_district != null && _district!.division != value) {
        _district = null;
      }
    });
  }

  void _chooseDistrict(District? value) {
    if (value == _district) {
      return;
    }
    setState(() {
      _district = value;
      if (value != null) {
        _division = value.division;
      }
    });
  }

  String _text(TextEditingController controller, int maxLength) =>
      InputValidators.sanitizeText(controller.text, maxLength: maxLength);

  /// Only the parts of the chosen kind are kept.
  AreaLocation _build() {
    final village = _kind == AreaKind.village;
    return AreaLocation(
      division: _division ?? _district?.division,
      district: _district,
      kind: _kind,
      upazila: village ? _text(_upazila, 60) : '',
      union: village ? _text(_union, 60) : '',
      village: village ? _text(_village, 80) : '',
      city: village ? '' : _text(_city, 80),
      thana: village ? '' : _text(_thana, 60),
      ward: village ? '' : _text(_ward, 20),
      area: village ? '' : _text(_area, 80),
      road: village ? '' : _text(_road, 60),
      house: village ? '' : _text(_house, 30),
      details: _text(_details, 120),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final t = context.appText;
    final p = context.palette;
    final language = s.language;
    final enabled = _division != null;

    final List<Widget> kindFields = _kind == AreaKind.village
        ? <Widget>[
            NeonTextField(
              label: s.locUpazila,
              hint: s.locUpazilaHint,
              controller: _upazila,
              prefixIcon: Icons.holiday_village_outlined,
              enabled: enabled,
              maxLength: 60,
            ),
            const SizedBox(height: AppSpacing.md),
            NeonTextField(
              label: s.locUnion,
              hint: s.locUnionHint,
              controller: _union,
              prefixIcon: Icons.account_balance_outlined,
              enabled: enabled,
              maxLength: 60,
            ),
            const SizedBox(height: AppSpacing.md),
            NeonTextField(
              label: s.locVillage,
              hint: s.locVillageHint,
              controller: _village,
              prefixIcon: Icons.home_work_outlined,
              enabled: enabled,
              maxLength: 80,
            ),
          ]
        : <Widget>[
            NeonTextField(
              label: s.locCity,
              hint: s.locCityHint,
              controller: _city,
              prefixIcon: Icons.location_city,
              enabled: enabled,
              maxLength: 80,
            ),
            const SizedBox(height: AppSpacing.md),
            NeonTextField(
              label: s.locThana,
              hint: s.locThanaHint,
              controller: _thana,
              prefixIcon: Icons.local_police_outlined,
              enabled: enabled,
              maxLength: 60,
            ),
            const SizedBox(height: AppSpacing.md),
            NeonTextField(
              label: s.locWard,
              hint: s.locWardHint,
              controller: _ward,
              prefixIcon: Icons.numbers,
              enabled: enabled,
              maxLength: 20,
            ),
            const SizedBox(height: AppSpacing.md),
            NeonTextField(
              label: s.locArea,
              hint: s.locAreaHint,
              controller: _area,
              prefixIcon: Icons.maps_home_work_outlined,
              enabled: enabled,
              maxLength: 80,
            ),
            const SizedBox(height: AppSpacing.md),
            NeonTextField(
              label: s.locRoad,
              hint: s.locRoadHint,
              controller: _road,
              prefixIcon: Icons.add_road,
              enabled: enabled,
              maxLength: 60,
            ),
            const SizedBox(height: AppSpacing.md),
            NeonTextField(
              label: s.locHouse,
              hint: s.locHouseHint,
              controller: _house,
              prefixIcon: Icons.home_outlined,
              enabled: enabled,
              maxLength: 30,
            ),
          ];

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Icon(Icons.location_on_outlined, color: p.accent),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(s.locationSheetTitle, style: t.title.copyWith(fontSize: 20)),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: s.actionCancel,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              children: [
                NeonDropdownField<Division>(
                  label: s.profileDivision,
                  hint: s.profileDivisionHint,
                  prefixIcon: Icons.public,
                  value: _division,
                  clearLabel: s.profileDivisionNone,
                  items: [
                    for (final value in Division.values)
                      (value, value.labelFor(language)),
                  ],
                  onChanged: _chooseDivision,
                ),
                const SizedBox(height: AppSpacing.md),
                NeonDropdownField<District>(
                  label: s.locDistrict,
                  hint: s.locDistrictHint,
                  prefixIcon: Icons.map_outlined,
                  value: _district,
                  clearLabel: s.profileDivisionNone,
                  items: [
                    for (final value in (_division == null
                        ? Districts.all
                        : Districts.of(_division!)))
                      (value, value.labelFor(language)),
                  ],
                  onChanged: _chooseDistrict,
                ),
                const SizedBox(height: AppSpacing.lg),
                // Village or city: the fields below change.
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: NeonTabBar(
                    selectedIndex: _kind.index,
                    onChanged: (index) => setState(() => _kind = AreaKind.values[index]),
                    tabs: [
                      NeonTab(label: s.locKindVillage, icon: Icons.holiday_village_outlined),
                      NeonTab(label: s.locKindCity, icon: Icons.location_city),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                ...kindFields,
                const SizedBox(height: AppSpacing.md),
                NeonTextField(
                  label: s.locDetails,
                  hint: s.locDetailsHint,
                  controller: _details,
                  prefixIcon: Icons.notes,
                  enabled: enabled,
                  maxLength: 120,
                  maxLines: 2,
                ),
                const SizedBox(height: AppSpacing.lg),
                NeonButton(
                  label: s.locConfirm,
                  icon: Icons.check,
                  onPressed: enabled ? () => Navigator.of(context).pop(_build()) : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(const AreaLocation()),
                    child: Text(s.locClear),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
