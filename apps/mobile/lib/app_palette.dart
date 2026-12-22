import 'package:flutter/material.dart';

/// PrepAhead's shared visual language: editorial typography, a near-white
/// paper canvas, deep ink, and one quiet forest accent. The aliases at the
/// bottom keep older feature screens source-compatible while they are refreshed
/// incrementally.
abstract final class AppPalette {
  static const Color paper = Color(0xFFFAFAF8);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF1C1C1A);
  static const Color mutedInk = Color(0xFF595959);
  static const Color outline = Color(0xFFECECE8);
  static const Color controlBorder = Color(0xFF808080);

  static const Color forest = Color(0xFF3A5A4A);
  static const Color forestDeep = Color(0xFF1F3D2C);
  static const Color forestSoft = Color(0xFFDCE8D5);
  static const Color terracotta = Color(0xFFD96F4E);
  static const Color terracottaSoft = Color(0xFFF8E0D2);
  static const Color gold = Color(0xFFE9A85C);

  static const Color peach = Color(0xFFF7EDE4);
  static const Color sky = Color(0xFFE7EEF5);
  static const Color butter = Color(0xFFF5F0DE);
  static const Color sage = Color(0xFFE9EFE4);
  static const Color lilac = Color(0xFFEEEAF4);
  static const Color blush = Color(0xFFF5E8EA);
  static const Color mint = Color(0xFFE4F0EA);

  static const Color darkPaper = Color(0xFF141410);
  static const Color darkSurface = Color(0xFF1F1F1A);
  static const Color darkOutline = Color(0xFF33332C);
  static const Color darkMuted = Color(0xFF9A968C);

  // Compatibility aliases for existing playful screens.
  static const Color linen = paper;
  static const Color spruce = forest;
  static const Color accentInk = forest;
  static const Color onDarkAccent = forestSoft;
  static const Color oliveInk = forest;
  static const Color orangeInk = forest;
  static const Color blueTint = sky;
  static const Color oliveTint = forestSoft;
  static const Color orangeTint = terracottaSoft;
  static const Color pinkTint = blush;
  static const Color pinkInk = Color(0xFFA63A26);
  static const Color softSlate = mint;
  static const Color deepBlue = ink;
  static const Color deepBlueAlt = forest;
  static const Color regentBlue = forest;
  static const Color asparagus = Color(0xFF7A9A83);
  static const Color fadedOrange = gold;
  static const Color majboWhite = paper;
  static const Color limedSpruce = forestDeep;
}

abstract final class AppType {
  static const display = TextStyle(
    fontFamily: 'Fraunces',
    fontSize: 32,
    fontWeight: FontWeight.w700,
    height: 1.06,
    letterSpacing: -0.6,
  );

  static const section = TextStyle(
    fontFamily: 'Fraunces',
    fontSize: 22,
    fontWeight: FontWeight.w700,
    height: 1.1,
  );

  static const overline = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.6,
  );
}
