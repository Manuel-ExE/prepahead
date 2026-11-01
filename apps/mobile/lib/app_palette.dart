import 'package:flutter/material.dart';

/// PrepAhead's UI palette, based on the five swatches in the reference pin.
///
/// The five reference colors are Regent Blue, Asparagus, Faded Orange,
/// Majbo White, and Limed Spruce. Supporting tints and darker text tones are
/// derived from those swatches to preserve contrast and component hierarchy.
abstract final class AppPalette {
  static const Color regentBlue = Color(0xFF759DA9);
  static const Color asparagus = Color(0xFF8EA249);
  static const Color fadedOrange = Color(0xFFF89254);
  static const Color majboWhite = Color(0xFFFCE1B6);
  static const Color limedSpruce = Color(0xFF2F4250);

  static const Color ink = limedSpruce;
  static const Color mutedInk = Color(0xFF526773);
  static const Color oliveInk = Color(0xFF586B2F);
  static const Color orangeInk = Color(0xFFAA5120);
  static const Color paper = majboWhite;
  static const Color surface = Color(0xFFFFFAF1);
  static const Color blueTint = Color(0xFFE6EFF1);
  static const Color oliveTint = Color(0xFFF0F2E4);
  static const Color orangeTint = Color(0xFFFFEDDA);
  static const Color outline = Color(0xFFE4D6BB);
  static const Color softSlate = Color(0xFFD2DEE0);
  static const Color deepBlue = Color(0xFF243642);
  static const Color deepBlueAlt = Color(0xFF455966);
}
