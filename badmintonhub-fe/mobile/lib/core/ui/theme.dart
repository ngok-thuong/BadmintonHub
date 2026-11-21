// Light-only ThemeData for SmashClub (DESIGN-SYSTEM §13). Dark theme intentionally not provided.
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import 'tokens.dart';
import 'typography.dart';

ThemeData buildRallyTheme({TargetPlatform? platform}) {
  final base = ThemeData(useMaterial3: true, brightness: Brightness.light, platform: platform);
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.court600,
    brightness: Brightness.light,
  ).copyWith(
    primary: AppColors.court600,
    onPrimary: Colors.white,
    secondary: AppColors.ink900,
    onSecondary: Colors.white,
    tertiary: AppColors.lime400,
    onTertiary: AppColors.ink900,
    error: AppColors.coral500,
    surface: AppColors.surface,
    onSurface: AppColors.text,
    outline: AppColors.line,
  );
  final textTheme = GoogleFonts.beVietnamProTextTheme(base.textTheme)
      .apply(bodyColor: AppColors.text, displayColor: AppColors.text)
      // TextField uses bodyLarge → `.input { font-size: 14.5px }`.
      .copyWith(bodyLarge: AppText.body.copyWith(fontSize: 14.5));
  return base.copyWith(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.paper,
    textTheme: textTheme,
    // Material Symbols Rounded at `"wght" 500, "opsz" 24` like `.ms` in app.css.
    iconTheme: const IconThemeData(weight: 500, opticalSize: 24, grade: 0, color: AppColors.text),
    splashFactory: platform == TargetPlatform.iOS ? NoSplash.splashFactory : InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.paper,
      foregroundColor: AppColors.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleTextStyle: AppText.headerTitle,
    ),
    dividerTheme: const DividerThemeData(color: AppColors.ink100, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      hintStyle: AppText.body.copyWith(fontSize: 14.5, color: AppColors.ink400),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.button), borderSide: const BorderSide(color: AppColors.line, width: 1.5)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.button), borderSide: const BorderSide(color: AppColors.line, width: 1.5)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.button), borderSide: const BorderSide(color: AppColors.court600, width: 1.5)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : AppColors.ink500),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.court600 : AppColors.ink200),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.sheet))),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.ink900,
      contentTextStyle: AppText.bodyStrong.copyWith(color: Colors.white),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(platform == TargetPlatform.iOS ? 16 : 8)),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
    }),
    cupertinoOverrideTheme: const CupertinoThemeData(primaryColor: AppColors.court600),
  );
}
