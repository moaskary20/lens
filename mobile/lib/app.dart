import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:lens/core/session_store.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/core/theme/lens_theme.dart';
import 'package:lens/features/splash/splash_page.dart';

class LensApp extends StatelessWidget {
  const LensApp({super.key});

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SessionStore.instance,
      builder: (context, _) {
        final locale = SessionStore.instance.locale;
        return AnnotatedRegion(
          value: LensTheme.overlay,
          child: MaterialApp(
            title: 'Lens',
            locale: Locale(locale),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            navigatorKey: navigatorKey,
            debugShowCheckedModeBanner: false,
            theme: LensTheme.dark(locale: locale),
            themeMode: ThemeMode.dark,
            builder: (context, child) {
              return DefaultTextStyle(
                style: LensTheme.text(
                  fontFamily: LensTheme.fontFamilyForLocale(locale),
                  color: LensColors.cream,
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                ),
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: const SplashPage(),
          ),
        );
      },
    );
  }
}
