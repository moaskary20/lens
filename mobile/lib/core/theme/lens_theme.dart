import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lens/core/theme/lens_colors.dart';

class LensTheme {
  const LensTheme._();

  /// Font used by the side menu — applied across the whole app.
  static const String fontFamily = 'Roboto';

  static const overlay = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: Brightness.dark,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: LensColors.charcoal,
    systemNavigationBarIconBrightness: Brightness.light,
    systemNavigationBarDividerColor: LensColors.charcoal,
  );

  static TextStyle text({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? height,
    double? letterSpacing,
    TextDecoration? decoration,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      letterSpacing: letterSpacing,
      decoration: decoration,
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme.dark(
      primary: LensColors.primary,
      onPrimary: LensColors.cream,
      secondary: LensColors.warning,
      error: LensColors.primaryDeep,
      surface: LensColors.charcoal,
      onSurface: LensColors.cream,
    );

    final base = Typography.material2021(platform: TargetPlatform.android).white;
    final textTheme = base.apply(
      fontFamily: fontFamily,
      bodyColor: LensColors.cream,
      displayColor: LensColors.cream,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: LensColors.charcoal,
      canvasColor: LensColors.charcoal,
      cardColor: LensColors.dark,
      fontFamily: fontFamily,
      typography: Typography.material2021(platform: TargetPlatform.android),
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: LensColors.charcoal,
        foregroundColor: LensColors.cream,
        elevation: 0,
        centerTitle: false,
        systemOverlayStyle: overlay,
        titleTextStyle: text(
          color: LensColors.cream,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      bottomAppBarTheme: const BottomAppBarThemeData(
        color: LensColors.charcoal,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      drawerTheme: const DrawerThemeData(backgroundColor: LensColors.charcoal),
      dialogTheme: DialogThemeData(
        backgroundColor: LensColors.charcoal,
        titleTextStyle: text(
          color: LensColors.cream,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: text(color: LensColors.cream, fontSize: 14),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: LensColors.charcoal,
        surfaceTintColor: Colors.transparent,
      ),
      listTileTheme: ListTileThemeData(
        titleTextStyle: text(
          color: LensColors.cream,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
        subtitleTextStyle: text(color: const Color(0xFF8E8B84), fontSize: 12),
      ),
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: text(color: const Color(0xFF8E8B84), fontSize: 15, fontWeight: FontWeight.w500),
        labelStyle: text(color: LensColors.cream, fontSize: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: LensColors.primary,
          foregroundColor: LensColors.cream,
          minimumSize: const Size.fromHeight(48),
          textStyle: text(fontSize: 15, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: text(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          textStyle: text(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
