import 'package:flutter/material.dart';

/// PrepAhead's UI palette, rethemed to the two JAMB brand colors:
/// Linen (#ECE7E2) for light surfaces and Spruce (#4A7766) for ink,
/// accents, and primary actions. Tints and shades below are derived
/// from those two hues only.
abstract final class AppPalette {
  static const Color linen = Color(0xFFECE7E2);
  static const Color spruce = Color(0xFF4A7766);

  static const Color ink = Color(0xFF2E453C);
  static const Color mutedInk = Color(0xFF6E7B74);
  static const Color oliveInk = spruce;
  static const Color orangeInk = spruce;
  static const Color paper = linen;
  static const Color surface = Color(0xFFF6F3EF);
  static const Color blueTint = Color(0xFFDCE5E1);
  static const Color oliveTint = Color(0xFFDDE7E2);
  static const Color orangeTint = Color(0xFFDCE5E1);
  static const Color pinkTint = Color(0xFFE3DDD7);
  static const Color pinkInk = spruce;
  static const Color outline = Color(0xFFD8D2CA);
  static const Color softSlate = Color(0xFFDDE5E2);
  static const Color deepBlue = Color(0xFF2E453C);
  static const Color deepBlueAlt = spruce;

  static const Color regentBlue = spruce;
  static const Color asparagus = Color(0xFF7FA396);
  static const Color fadedOrange = spruce;
  static const Color majboWhite = linen;
  static const Color limedSpruce = Color(0xFF2E453C);
}
