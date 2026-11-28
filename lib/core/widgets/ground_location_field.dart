import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_strings.dart';
import '../location/ground_location.dart';
import '../location/map_providers.dart';
import '../location/maps_link.dart';
import '../security/validation_issue.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'glass_card.dart';
import 'map_picker_sheet.dart';
import 'neon_button.dart';
import 'neon_text_field.dart';

/// Fields for a ground (playing field): its name and where it is on the map.
///
/// The map position can come from a pin chosen on the map inside the app, or from a link
/// pasted from Google Maps. A link with the point in it also places the pin. Put it
/// inside a [Form] so the link is checked.
class GroundLocationField extends ConsumerStatefulWidget {
  const GroundLocationField({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final GroundLocation value;
  final ValueChanged<GroundLocation> onChanged;

  @override
  ConsumerState<GroundLocationField> createState() => _GroundLocationFieldState();
}

class _GroundLocationFieldState extends ConsumerState<GroundLocationField> {
  late final TextEditingController _name;
  late final TextEditingController _link;
  late GroundLocation _value;

  @override
  void initState() {
    super.initState();
    _value = widget.value;
    _name = TextEditingController(text: _value.name);
    _link = TextEditingController(text: _value.mapsLink);
  }

  @override
  void dispose() {
    _name.dispose();
    _link.dispose();
    super.dispose();
  }

  void _update(GroundLocation next) {
    setState(() => _value = next);
    widget.onChanged(next);
  }

  void _onLinkChanged(String text) {
    // A link with the point inside it places the pin. Otherwise the old pin stays.
    _update(_value.copyWith(mapsLink: text, pin: MapsLink.pinFrom(text)));
  }

  Future<void> _pickOnMap() async {
    final pin = await MapPickerSheet.show(context, start: _value.pin);
    if (pin != null && mounted) {
      // The pin replaces the link, so the two never disagree.
      _link.clear();
      _update(_value.copyWith(pin: pin, mapsLink: ''));
    }
  }

  Future<void> _open() async {
    final url = _value.openUrl;
    if (url == null) {
      return;
    }
    final s = context.s;
    final messenger = ScaffoldMessenger.of(context);
    final opened = await ref.read(urlOpenerProvider).open(url);
    if (!opened && mounted) {
      messenger.showSnackBar(SnackBar(content: Text(s.mapOpenFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final t = context.appText;
    final factory = ref.watch(mapViewFactoryProvider);
    final pin = _value.pin;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NeonTextField(
          label: s.groundNameLabel,
          hint: s.groundNameHint,
          controller: _name,
          prefixIcon: Icons.stadium_outlined,
          maxLength: 80,
          onChanged: (text) => _update(_value.copyWith(name: text)),
        ),
        const SizedBox(height: AppSpacing.md),
        if (factory != null && pin == null)
          NeonButton(
            label: s.mapPick,
            icon: Icons.map_outlined,
            style: NeonButtonStyle.outline,
            onPressed: _pickOnMap,
          ),
        if (factory != null && pin != null) ...[
          ClipRRect(
            borderRadius: AppRadius.lgAll,
            child: SizedBox(
              key: const Key('ground_map_preview'),
              height: 170,
              child: IgnorePointer(child: factory.preview(pin)),
            ),
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          Text(pin.coordinatesText, style: t.caption),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              NeonButton(
                label: s.mapChange,
                icon: Icons.edit_location_alt_outlined,
                style: NeonButtonStyle.outline,
                expand: false,
                onPressed: _pickOnMap,
              ),
              NeonButton(
                label: s.mapRemove,
                icon: Icons.location_off_outlined,
                style: NeonButtonStyle.outline,
                expand: false,
                onPressed: () => _update(_value.copyWith(clearPin: true)),
              ),
            ],
          ),
        ],
        if (factory == null && pin != null)
          GlassCard(
            child: Row(
              children: [
                Icon(Icons.location_on, color: p.accent),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: Text(pin.coordinatesText, style: t.body)),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        NeonTextField(
          label: s.mapsLinkLabel,
          hint: s.mapsLinkHint,
          controller: _link,
          prefixIcon: Icons.link,
          keyboardType: TextInputType.url,
          maxLength: 500,
          onChanged: _onLinkChanged,
          validator: (value) => MapsLink.isAcceptable(value)
              ? null
              : s.validation(ValidationIssue.mapsLinkInvalid),
        ),
        if (_value.openUrl != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: NeonButton(
              label: s.mapOpen,
              icon: Icons.open_in_new,
              style: NeonButtonStyle.outline,
              expand: false,
              onPressed: _open,
            ),
          ),
        ],
      ],
    );
  }
}
