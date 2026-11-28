import 'package:flutter/material.dart';

import '../../domain/fixture_enums.dart';
import '../fixture_ui_kit.dart';
import '../l10n/fixture_strings.dart';

/// Format choice card with a tiny drawing of the structure.
class FormatCard extends StatelessWidget {
  const FormatCard({
    super.key,
    required this.format,
    required this.selected,
    required this.onTap,
  });

  final FixtureFormat format;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = FixtureStrings.of(context);
    final name = s.formatName(format);
    return FxCard(
      key: ValueKey<String>('format-${format.wire}'),
      selected: selected,
      onTap: onTap,
      semanticsLabel: selected
          ? s.t('fixture.a11y.formatSelected', {'format': name})
          : name,
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 56,
            height: 56,
            child: CustomPaint(
              painter: _FormatPainter(format, Theme.of(context).colorScheme.primary,
                  Theme.of(context).colorScheme.outline),
            ),
          ),
          const SizedBox(width: FxSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(name, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(s.formatDescription(format), style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          if (selected) Icon(Icons.check_circle, color: Theme.of(context).colorScheme.primary),
        ],
      ),
    );
  }
}

class _FormatPainter extends CustomPainter {
  _FormatPainter(this.format, this.accent, this.line);

  final FixtureFormat format;
  final Color accent;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = line
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final a = Paint()..color = accent;
    final w = size.width, h = size.height;
    switch (format) {
      case FixtureFormat.knockout:
        canvas.drawPath(
            Path()
              ..moveTo(0, h * .15)..lineTo(w * .4, h * .15)..lineTo(w * .4, h * .5)
              ..moveTo(0, h * .85)..lineTo(w * .4, h * .85)..lineTo(w * .4, h * .5)
              ..moveTo(w * .4, h * .5)..lineTo(w * .8, h * .5),
            p);
        canvas.drawCircle(Offset(w * .85, h * .5), 5, a);
      case FixtureFormat.league:
        for (var i = 0; i < 4; i++) {
          canvas.drawLine(Offset(0, h * (.1 + i * .27)), Offset(w, h * (.1 + i * .27)), p);
        }
        canvas.drawCircle(Offset(w * .2, h * .1), 4, a);
      case FixtureFormat.groupStage:
        canvas.drawRRect(RRect.fromLTRBR(0, 0, w * .46, h * .46, const Radius.circular(6)), p);
        canvas.drawRRect(RRect.fromLTRBR(w * .54, 0, w, h * .46, const Radius.circular(6)), p);
        canvas.drawRRect(RRect.fromLTRBR(0, h * .54, w * .46, h, const Radius.circular(6)), p);
        canvas.drawRRect(RRect.fromLTRBR(w * .54, h * .54, w, h, const Radius.circular(6)), p);
      case FixtureFormat.groupKnockout:
        canvas.drawRRect(RRect.fromLTRBR(0, 0, w * .35, h * .46, const Radius.circular(5)), p);
        canvas.drawRRect(RRect.fromLTRBR(0, h * .54, w * .35, h, const Radius.circular(5)), p);
        canvas.drawPath(
            Path()
              ..moveTo(w * .35, h * .23)..lineTo(w * .6, h * .23)..lineTo(w * .6, h * .5)
              ..moveTo(w * .35, h * .77)..lineTo(w * .6, h * .77)..lineTo(w * .6, h * .5)
              ..moveTo(w * .6, h * .5)..lineTo(w * .85, h * .5),
            p);
        canvas.drawCircle(Offset(w * .9, h * .5), 4, a);
      case FixtureFormat.doubleElimination:
        canvas.drawLine(Offset(0, h * .25), Offset(w * .8, h * .25), p);
        canvas.drawLine(Offset(0, h * .75), Offset(w * .8, h * .75), p);
        canvas.drawLine(Offset(w * .3, h * .25), Offset(w * .3, h * .75), p);
        canvas.drawCircle(Offset(w * .88, h * .5), 5, a);
    }
  }

  @override
  bool shouldRepaint(_FormatPainter old) =>
      old.format != format || old.accent != accent || old.line != line;
}
