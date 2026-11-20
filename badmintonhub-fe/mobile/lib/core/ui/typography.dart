// Typography scale (DESIGN-SYSTEM §3). Be Vietnam Pro for text, Space Grotesk (tabular) for numbers.
import 'package:flutter/widgets.dart';
import 'package:google_fonts/google_fonts.dart';

import 'tokens.dart';

abstract final class AppText {
  static TextStyle _t(double size, double height, FontWeight w, [double ls = 0, Color color = AppColors.text]) =>
      GoogleFonts.beVietnamPro(fontSize: size, height: height / size, fontWeight: w, letterSpacing: ls * size, color: color);

  static TextStyle get display => _t(34, 38, FontWeight.w800, -0.035);
  static TextStyle get h1 => _t(26, 32, FontWeight.w800, -0.025);
  static TextStyle get h2 => _t(20, 26, FontWeight.w800, -0.015);
  static TextStyle get h3 => _t(16, 22, FontWeight.w700, -0.01);
  static TextStyle get section => _t(17, 22, FontWeight.w800, -0.02);
  static TextStyle get headerTitle => _t(18, 24, FontWeight.w800, -0.02);
  static TextStyle get body => _t(14, 20, FontWeight.w400);
  static TextStyle get bodyStrong => _t(14, 20, FontWeight.w600);
  static TextStyle get small => _t(12, 16, FontWeight.w400, 0, AppColors.muted);
  static TextStyle get smallStrong => _t(12, 16, FontWeight.w700);
  static TextStyle get label => _t(13, 18, FontWeight.w700);
  static TextStyle get micro => _t(10.5, 14, FontWeight.w700, 0.07, AppColors.muted);
  static TextStyle get button => _t(14.5, 20, FontWeight.w700, -0.005);

  /// Numbers: Elo, money, scores, timers, codes (tabular figures).
  static TextStyle num(double size, {FontWeight weight = FontWeight.w700, Color color = AppColors.text, double? height}) =>
      GoogleFonts.spaceGrotesk(
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        letterSpacing: -0.02 * size,
        fontFeatures: const [FontFeature.tabularFigures()],
      );

  static TextStyle get score => num(56, height: 1);
  static TextStyle get money => num(32, height: 36 / 32);
}
