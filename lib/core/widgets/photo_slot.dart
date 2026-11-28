import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// A place to add one picture (tournament poster, ground photo, prize photo). Empty it
/// shows an invitation to add a picture, with a picture it shows the picture and a
/// button to remove it. Tapping it runs [onPick].
class PhotoSlot extends StatelessWidget {
  const PhotoSlot({
    super.key,
    required this.label,
    required this.hint,
    required this.bytes,
    required this.onPick,
    required this.onRemove,
    required this.removeLabel,
    this.icon = Icons.add_photo_alternate_outlined,
    this.aspectRatio = 16 / 9,
    this.isRequired = false,
  });

  final String label;

  /// Short help shown while the slot is empty, for example "JPG or PNG".
  final String hint;
  final Uint8List? bytes;
  final VoidCallback onPick;
  final VoidCallback onRemove;
  final String removeLabel;
  final IconData icon;
  final double aspectRatio;
  final bool isRequired;

  @override
  Widget build(BuildContext context) {
    final AppPalette p = context.palette;
    final AppText t = context.appText;
    final Uint8List? picture = bytes;

    return Column(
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
          label: label,
          excludeSemantics: true,
          onTap: onPick,
          child: ClipRRect(
            borderRadius: AppRadius.lgAll,
            child: AspectRatio(
              aspectRatio: aspectRatio,
              child: Material(
                color: p.surface,
                child: InkWell(
                  onTap: onPick,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: AppRadius.lgAll,
                      border: Border.all(color: p.border),
                    ),
                    child: picture == null
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(icon, size: 36, color: p.accent),
                                const SizedBox(height: AppSpacing.xs),
                                Text(hint, style: t.caption),
                              ],
                            ),
                          )
                        : Stack(
                            fit: StackFit.expand,
                            children: <Widget>[
                              Image.memory(
                                picture,
                                fit: BoxFit.cover,
                                gaplessPlayback: true,
                                errorBuilder:
                                    (BuildContext c, Object e, StackTrace? s) =>
                                        Icon(icon, color: p.textMuted),
                              ),
                              Positioned(
                                top: AppSpacing.xs,
                                right: AppSpacing.xs,
                                child: IconButton.filled(
                                  icon: const Icon(Icons.close),
                                  tooltip: removeLabel,
                                  onPressed: onRemove,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
