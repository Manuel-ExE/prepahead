import 'package:flutter/material.dart';

/// PrepAhead's UI palette, rethemed to linen surfaces and spruce accents.
/// Foreground aliases use darker or lighter tones where needed to preserve
/// readable contrast on their intended background.
abstract final class AppPalette {
  static const Color linen = Color(0xFFECE7E2);
  static const Color spruce = Color(0xFF4A7766);
  static const Color accentInk = Color(0xFF3D6656);
  static const Color ink = Color(0xFF2E453C);
  static const Color mutedInk = Color(0xFF536259);
  static const Color onDarkAccent = Color(0xFFC6DDD0);
  static const Color controlBorder = Color(0xFF7A857E);

  static const Color oliveInk = accentInk;
  static const Color orangeInk = accentInk;
  static const Color paper = linen;
  static const Color surface = Color(0xFFF6F3EF);
  static const Color blueTint = Color(0xFFDCE5E1);
  static const Color oliveTint = Color(0xFFDDE7E2);
  static const Color orangeTint = Color(0xFFDCE5E1);
  static const Color pinkTint = Color(0xFFE3DDD7);
  static const Color pinkInk = accentInk;
  static const Color outline = Color(0xFFD8D2CA);
  static const Color softSlate = Color(0xFFDDE5E2);
  static const Color deepBlue = Color(0xFF2E453C);
  static const Color deepBlueAlt = spruce;

  static const Color regentBlue = accentInk;
  static const Color asparagus = Color(0xFF7FA396);
  static const Color fadedOrange = onDarkAccent;
  static const Color majboWhite = linen;
  static const Color limedSpruce = Color(0xFF2E453C);
}
