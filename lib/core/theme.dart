import 'package:flutter/material.dart';

class AppColors {
  static const tealDark   = Color(0xFF3B8FE8);
  static const tealMid    = Color(0xFF68B5FC);
  static const mintBg     = Color(0xFFD6ECFF);
  static const yellowBg   = Color(0xFFF5E8A0);
  static const black      = Color(0xFF0A0A0A);
  static const card       = Color(0xFF141414);
  static const cardBorder = Color(0xFF252525);
  static const surface    = Color(0xFF1A1A1A);
  static const divider    = Color(0xFF222222);
}

ThemeData lightTheme = ThemeData(
  brightness: Brightness.light,
  scaffoldBackgroundColor: const Color(0xFFF0F5FF),
  colorScheme: const ColorScheme.light(
    primary: AppColors.tealDark,
    surface: Colors.white,
  ),
  cardTheme: CardThemeData(
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: AppColors.tealDark,
    foregroundColor: Colors.white,
    elevation: 0,
  ),
);

ThemeData darkTheme = ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: AppColors.black,
  colorScheme: const ColorScheme.dark(
    primary: Colors.white,
    surface: AppColors.card,
  ),
  cardTheme: CardThemeData(
    color: AppColors.card,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: AppColors.cardBorder, width: 0.5),
    ),
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: Color(0xFF111111),
    foregroundColor: Colors.white,
    elevation: 0,
  ),
);