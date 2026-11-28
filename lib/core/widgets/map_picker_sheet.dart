import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_strings.dart';
import '../location/map_pin.dart';
import '../location/map_providers.dart';
import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'glass_card.dart';
import 'neon_button.dart';

/// Full-height map for choosing a ground. A pin stays in the middle of the screen. The
/// person moves the map until the pin is on the ground, then taps "Use this spot".
///
/// Returns the chosen [MapPin], or null if closed. Only works when the map is set up
/// in the build (see `mapViewFactoryProvider`).
class MapPickerSheet extends ConsumerStatefulWidget {
  const MapPickerSheet({super.key, this.start});

  /// Where the map opens. Null opens all of Bangladesh.
  final MapPin? start;

  static Future<MapPin?> show(BuildContext context, {MapPin? start}) {
    return showModalBottomSheet<MapPin>(
      context: context,
      isScrollControlled: true,
      // The map moves with a finger. The sheet must not move with it.
      enableDrag: false,
      useSafeArea: true,
      backgroundColor: context.palette.bgBase,
      builder: (BuildContext sheetContext) => MapPickerSheet(start: start),
    );
  }

  @override
  ConsumerState<MapPickerSheet> createState() => _MapPickerSheetState();
}

class _MapPickerSheetState extends ConsumerState<MapPickerSheet> {
  double? _latitude;
  double? _longitude;
  bool _moved = false;
  bool _outside = false;

  @override
  void initState() {
    super.initState();
    _latitude = widget.start?.latitude;
    _longitude = widget.start?.longitude;
  }

  void _onMoved(double latitude, double longitude) {
    _latitude = latitude;
    _longitude = longitude;
    if (!_moved || _outside) {
      setState(() {
        _moved = true;
        _outside = false;
      });
    }
  }

  void _confirm() {
    final latitude = _latitude;
    final longitude = _longitude;
    if (latitude == null || longitude == null) {
      return;
    }
    final pin = MapPin.tryCreate(latitude, longitude);
    if (pin == null) {
      setState(() => _outside = true);
      return;
    }
    Navigator.of(context).pop(pin);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final p = context.palette;
    final t = context.appText;
    final factory = ref.watch(mapViewFactoryProvider);
    final canConfirm = _moved || widget.start != null;

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.9,
      child: Stack(
        children: [
          Positioned.fill(
            child: factory == null
                ? const SizedBox.shrink()
                : factory.picker(start: widget.start, onMoved: _onMoved),
          ),
          // The pin. Its tip is in the middle of the map.
          IgnorePointer(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 44),
                child: Icon(Icons.location_on, size: 48, color: p.danger),
              ),
            ),
          ),
          Positioned(
            top: AppSpacing.md,
            left: AppSpacing.md,
            right: AppSpacing.md,
            child: GlassCard(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.xs,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _outside ? s.mapOutside : s.mapMoveHint,
                      style: t.caption.copyWith(
                        color: _outside ? p.danger : p.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: s.actionCancel,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: AppSpacing.lg,
            right: AppSpacing.lg,
            bottom: AppSpacing.lg,
            child: NeonButton(
              label: s.mapUseHere,
              icon: Icons.check,
              onPressed: canConfirm ? _confirm : null,
            ),
          ),
        ],
      ),
    );
  }
}
