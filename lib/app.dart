import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'models/enums.dart';
import 'navigation/app_navigator.dart';
import 'screens/monitor_screen.dart';
import 'screens/root_gate.dart';
import 'store/session_store.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';

/// Root widget (port of `App.tsx` + the theme / navigation setup in
/// `RootNavigator.tsx`): applies the chosen theme + language and hosts the
/// navigator.
class DriverGuardApp extends StatelessWidget {
  const DriverGuardApp({super.key, required this.routeTracker});

  final RouteTracker routeTracker;

  static final ThemeData _lightTheme =
      buildAppTheme(AppColors.light, Brightness.light);
  static final ThemeData _darkTheme =
      buildAppTheme(AppColors.dark, Brightness.dark);

  @override
  Widget build(BuildContext context) {
    final (:theme, :language) = context.select<SessionStore,
        ({ThemePreference theme, AppLanguage language})>(
      (s) => (theme: s.settings.theme, language: s.settings.language),
    );

    return MaterialApp(
      title: 'DriverGuard',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      navigatorObservers: [routeTracker],
      theme: _lightTheme,
      darkTheme: _darkTheme,
      themeMode: switch (theme) {
        ThemePreference.system => ThemeMode.system,
        ThemePreference.light => ThemeMode.light,
        ThemePreference.dark => ThemeMode.dark,
      },
      locale: Locale(language.wire),
      supportedLocales: const [Locale('en'), Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) {
        // Transparent status bar, icons contrasting with the current theme
        // (`<StatusBar translucent barStyle=... />` in App.tsx).
        final dark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            statusBarBrightness: dark ? Brightness.dark : Brightness.light,
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const RootGate(),
      onGenerateRoute: (settings) {
        if (settings.name == AppRoutes.monitor) {
          // Full-screen, fades in, no swipe-back (see PopScope in the screen).
          return PageRouteBuilder<void>(
            settings: settings,
            fullscreenDialog: true,
            transitionDuration: const Duration(milliseconds: 250),
            pageBuilder: (_, _, _) => const MonitorScreen(),
            transitionsBuilder: (_, animation, _, child) =>
                FadeTransition(opacity: animation, child: child),
          );
        }
        return null;
      },
    );
  }
}
