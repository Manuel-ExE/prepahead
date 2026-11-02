import 'package:flutter/material.dart';

/// PrepAhead's UI palette, based on the five swatches in the reference pin.
///
/// The five reference colors are Regent Blue, Asparagus, Faded Orange,
/// Majbo White, and Limed Spruce. Supporting tints and darker text tones are
/// derived from those swatches to preserve contrast and component hierarchy.
abstract final class AppPalette {
  static const Color regentBlue = Color(0xFF94C9D7);
  static const Color asparagus = Color(0xFFA8C8B3);
  static const Color fadedOrange = Color(0xFFFFC96D);
  static const Color majboWhite = Color(0xFFFFF0D7);
  static const Color limedSpruce = Color(0xFF202E35);

  static const Color ink = limedSpruce;
  static const Color mutedInk = Color(0xFF6A6C69);
  static const Color oliveInk = Color(0xFF3F6258);
  static const Color orangeInk = Color(0xFF9B5A28);
  static const Color paper = majboWhite;
  static const Color surface = Color(0xFFFFFBF4);
  static const Color blueTint = Color(0xFFDDF0F2);
  static const Color oliveTint = Color(0xFFE4F0E8);
  static const Color orangeTint = Color(0xFFFFE5A9);
  static const Color pinkTint = Color(0xFFF5C0CB);
  static const Color pinkInk = Color(0xFF9B5267);
  static const Color outline = Color(0xFFE5D6BE);
  static const Color softSlate = Color(0xFFD3E6E7);
  static const Color deepBlue = Color(0xFF20343B);
  static const Color deepBlueAlt = Color(0xFF3B555C);
}
