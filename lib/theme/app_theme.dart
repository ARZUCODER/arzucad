import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  static const Color bg = Color(0xFF0D1117);
  static const Color surface = Color(0xFF161B22);
  static const Color surfaceAlt = Color(0xFF1C2230);
  static const Color border = Color(0xFF2A3240);
  static const Color accent = Color(0xFF00E5A0);
  static const Color accent2 = Color(0xFF3D8BFF);
  static const Color text = Color(0xFFE6EDF3);
  static const Color textDim = Color(0xFF8B96A5);
  static const Color danger = Color(0xFFFF6B6B);

  static ThemeData get dark {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(
        surface: surface,
        primary: accent,
        secondary: accent2,
        error: danger,
      ),
      textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(
        bodyColor: text,
        displayColor: text,
      ),
      dividerColor: border,
    );
  }

  static TextStyle mono({double size = 12, Color? color, FontWeight? weight}) {
    return GoogleFonts.jetBrainsMono(
      fontSize: size,
      color: color ?? text,
      fontWeight: weight,
    );
  }
}
