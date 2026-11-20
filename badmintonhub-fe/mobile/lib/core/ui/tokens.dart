// SmashClub "Rally" design tokens — source of truth: docs/design/DESIGN-SYSTEM.md
// Mirrors badmintonhub-fe/prototype/assets/js/theme.js. Do not hard-code colors in widgets; use these.
import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';

abstract final class AppColors {
  // ink (navy)
  static const ink950 = Color(0xFF070A1A);
  static const ink900 = Color(0xFF0B1026);
  static const ink800 = Color(0xFF141B3A);
  static const ink700 = Color(0xFF232B52);
  static const ink600 = Color(0xFF3A4370);
  static const ink500 = Color(0xFF6B7290);
  static const ink400 = Color(0xFF9AA0B8);
  static const ink300 = Color(0xFFC5C9D8);
  static const ink200 = Color(0xFFE4E7F0);
  static const ink100 = Color(0xFFEEF0F6);
  static const ink50 = Color(0xFFF5F6FA);
  // court (action blue)
  static const court700 = Color(0xFF0F3FCC);
  static const court600 = Color(0xFF1E5BFF);
  static const court500 = Color(0xFF3D74FF);
  static const court400 = Color(0xFF6B95FF);
  static const court200 = Color(0xFFC7D6FF);
  static const court100 = Color(0xFFE6EDFF);
  static const court50 = Color(0xFFF2F6FF);
  // lime (live / highlight — only on dark, or as background for ink text)
  static const lime600 = Color(0xFF7FA300);
  static const lime500 = Color(0xFFB8E62E);
  static const lime400 = Color(0xFFD4FF3A);
  static const lime200 = Color(0xFFEBFF9E);
  static const lime100 = Color(0xFFF4FFD1);
  static const limeText = Color(0xFF5E7A00); // lime-ish text on light backgrounds
  // coral (loss / debt / error)
  static const coral600 = Color(0xFFE0392D);
  static const coral500 = Color(0xFFFF5A4E);
  static const coral200 = Color(0xFFFFC2BC);
  static const coral100 = Color(0xFFFFE9E6);
  // gold (rank / warning / admin)
  static const gold600 = Color(0xFFC98A00);
  static const gold500 = Color(0xFFFFB800);
  static const gold400 = Color(0xFFFFC83D);
  static const gold100 = Color(0xFFFFF4D1);
  static const goldText = Color(0xFF9A6A00);
  // semantic aliases
  static const paper = ink50;
  static const surface = Color(0xFFFFFFFF);
  static const surfaceSoft = ink100;
  static const line = ink200;
  static const muted = ink500;
  static const text = ink900;
  static const action = court600;
  // avatar tints (av-1…6)
  static const avatarTints = <(Color, Color)>[
    (court100, court700),
    (lime100, limeText),
    (coral100, coral600),
    (gold100, goldText),
    (Color(0xFFEDE7FF), Color(0xFF5B3FD1)),
    (Color(0xFFE0F7F1), Color(0xFF0E8C6B)),
  ];
}

abstract final class AppRadius {
  static const card = 20.0;
  static const hero = 24.0;
  static const button = 14.0;
  static const buttonSm = 11.0;
  static const buttonLg = 16.0;
  static const sheet = 28.0;
  static const navBar = 22.0;
  static const soft = 16.0;
  static const pill = 999.0;
}

abstract final class AppSpace {
  static const s4 = 4.0;
  static const s8 = 8.0;
  static const s12 = 12.0;
  static const s16 = 16.0;
  static const s20 = 20.0;
  static const s24 = 24.0;
  static const s32 = 32.0;
  static const pageGutter = 16.0;
  static const sectionGap = 20.0;
  static const maxAppWidth = 430.0;
}

abstract final class AppShadows {
  static const card = [
    BoxShadow(color: Color(0x0A0B1026), blurRadius: 2, offset: Offset(0, 1)),
    BoxShadow(color: Color(0x240B1026), blurRadius: 24, spreadRadius: -12, offset: Offset(0, 8)),
  ];
  static const lift = [
    BoxShadow(color: Color(0x0F0B1026), blurRadius: 4, offset: Offset(0, 2)),
    BoxShadow(color: Color(0x470B1026), blurRadius: 40, spreadRadius: -16, offset: Offset(0, 18)),
  ];
  static const hero = [
    BoxShadow(color: Color(0xB30B1026), blurRadius: 44, spreadRadius: -20, offset: Offset(0, 20)),
  ];
  static const court = [
    BoxShadow(color: Color(0x8C1E5BFF), blurRadius: 30, spreadRadius: -10, offset: Offset(0, 10)),
  ];
  static const lime = [
    BoxShadow(color: Color(0xCCAAD214), blurRadius: 24, spreadRadius: -10, offset: Offset(0, 10)),
  ];
}

abstract final class AppMotion {
  static const easeOut = Cubic(.16, 1, .3, 1);
  static const spring = Cubic(.34, 1.56, .64, 1);
  static const fast = Duration(milliseconds: 200);
  static const base = Duration(milliseconds: 400);
  static const slow = Duration(milliseconds: 600);
  static const count = Duration(milliseconds: 1200);
  static const stagger = Duration(milliseconds: 60);
}
