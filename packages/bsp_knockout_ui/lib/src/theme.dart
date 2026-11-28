import 'package:flutter/material.dart';

/// Colour tokens of the knockout UI (dark navy with neon green / electric blue / gold accents).
abstract final class KbColors {
  static const Color bg = Color(0xFF06112A);
  static const Color bgDeep = Color(0xFF040A1C);
  static const Color s1 = Color(0xFF0D1F45);
  static const Color s2 = Color(0xFF132B5C);
  static const Color ln = Color(0xFF2B4580);
  static const Color tx = Color(0xFFE9F0FF);
  static const Color mu = Color(0xFF93A7D1);
  static const Color gr = Color(0xFF22C55E);
  static const Color bl = Color(0xFF4C8DFF);
  static const Color au = Color(0xFFF6B93B);
  static const Color rd = Color(0xFFFF6B6B);
  static const Color onAccent = Color(0xFF04122E);
}

const List<String> kbFontFallback = ['Hind Siliguri', 'Noto Sans Bengali'];

TextStyle kbText({double size = 14, FontWeight? weight, Color color = KbColors.tx, FontStyle? style, double? height, double? letterSpacing}) => TextStyle(
      fontSize: size,
      fontWeight: weight,
      color: color,
      fontStyle: style,
      height: height,
      letterSpacing: letterSpacing,
      fontFamilyFallback: kbFontFallback,
    );
