import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AlMarriTheme {
  static const Color colorPrimary = Color(0xFF1e293b);
  static const Color colorSecondary = Color(0xFF3b82f6);
  static const Color colorGold = Color(0xFFFFD700);
  static const Color colorBg = Color(0xFFf1f5f9);

  static ThemeData themeData() {
    return ThemeData(
      primaryColor: colorPrimary,
      scaffoldBackgroundColor: colorBg,
      textTheme: GoogleFonts.tajawalTextTheme(),
      useMaterial3: true,
      colorScheme: ColorScheme.fromSwatch(
        primarySwatch: Colors.blue,
      ).copyWith(secondary: colorSecondary),
    );
  }
}
