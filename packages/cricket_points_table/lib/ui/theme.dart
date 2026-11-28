import 'package:flutter/material.dart';

class AppColors {
  static const bg = Color(0xFF0A1230);
  static const card = Color(0xFF111C44);
  static const card2 = Color(0xFF16245A);
  static const line = Color(0xFF24357A);
  static const rowLine = Color(0xFF1A2A68);
  static const text = Color(0xFFEAF0FF);
  static const mute = Color(0xFF8FA0D0);
  static const green = Color(0xFF39FF88);
  static const blue = Color(0xFF2F8CFF);
  static const lightBlue = Color(0xFF7FD2FF);
  static const badgeBlue = Color(0xFF8FC0FF);
  static const red = Color(0xFFFF6B81);
  static const amber = Color(0xFFFFD37A);
  static const bronze = Color(0xFF7D8FD0);
  static const tintGreen = Color(0x1039FF88);
  static const tintBlue = Color(0x102F8CFF);
  static const darkGreenText = Color(0xFF04210F);
}

ThemeData buildTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.bg,
    colorScheme: base.colorScheme.copyWith(
      primary: AppColors.green,
      secondary: AppColors.blue,
      surface: AppColors.card,
    ),
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.text,
      displayColor: AppColors.text,
    ),
  );
}
