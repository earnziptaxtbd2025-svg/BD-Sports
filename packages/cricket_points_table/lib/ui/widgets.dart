import 'package:flutter/material.dart';

import 'theme.dart';

/// Only absolute http(s) URLs are ever loaded (same idea as safeUrl() in the HTML version).
String? safeUrl(String? u) =>
    (u != null && RegExp(r'^https?://').hasMatch(u)) ? u : null;

String initials(String name) => name
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .take(2)
    .map((w) => w[0])
    .join()
    .toUpperCase();

class LogoBox extends StatelessWidget {
  final String? url;
  final String name;
  final double size;
  final bool circle;
  final double radius;
  final Color borderColor;
  final double borderWidth;
  final double fontSize;
  final Color textColor;

  const LogoBox({
    super.key,
    required this.url,
    required this.name,
    this.size = 26,
    this.circle = true,
    this.radius = 16,
    this.borderColor = AppColors.line,
    this.borderWidth = 1,
    this.fontSize = 11,
    this.textColor = AppColors.mute,
  });

  @override
  Widget build(BuildContext context) {
    final safe = safeUrl(url);
    final fallback = Center(
      child: Text(
        initials(name),
        style: TextStyle(
            color: textColor, fontSize: fontSize, fontWeight: FontWeight.w700),
      ),
    );
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.bg,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(radius),
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      child: safe == null
          ? fallback
          : Image.network(
              safe,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => fallback,
            ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  final Color color;
  final double radius;
  const _DashedRRectPainter(this.color, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Offset.zero & size, Radius.circular(radius)));
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
        d += 8;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter old) =>
      old.color != color || old.radius != radius;
}

class _DashedLinePainter extends CustomPainter {
  final Color color;
  const _DashedLinePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 1), Offset(x + 6, 1), paint);
      x += 10;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter old) => old.color != color;
}

/// Horizontal dashed line (qualification cut-off marker).
class DashedLine extends StatelessWidget {
  final Color color;
  const DashedLine({super.key, this.color = AppColors.green});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 2,
        width: double.infinity,
        child: CustomPaint(painter: _DashedLinePainter(color)),
      );
}

/// Dashed-border message box used for loading / empty / error states.
class StateBox extends StatelessWidget {
  final String text;
  final bool error;
  final VoidCallback? onRetry;
  final EdgeInsets margin;

  const StateBox({
    super.key,
    required this.text,
    this.error = false,
    this.onRetry,
    this.margin = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final color = error ? AppColors.red : AppColors.line;
    return Container(
      width: double.infinity,
      margin: margin,
      child: CustomPaint(
        painter: _DashedRRectPainter(color, 16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: error ? const Color(0xFFFFC2CB) : AppColors.mute,
                ),
              ),
              if (onRetry != null) ...[
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: onRetry,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.blue,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text('Retry'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class InfoBadge extends StatelessWidget {
  final String text;
  final Color border;
  final Color color;
  const InfoBadge(this.text,
      {super.key, this.border = AppColors.line, this.color = AppColors.mute});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: border),
        ),
        child: Text(text, style: TextStyle(fontSize: 12, color: color)),
      );
}
