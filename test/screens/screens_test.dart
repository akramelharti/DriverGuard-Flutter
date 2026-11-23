import 'dart:async';
import 'dart:io' show SocketException;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:driverguard/app.dart';
import 'package:driverguard/models/enums.dart';
import 'package:driverguard/navigation/app_navigator.dart';
import 'package:driverguard/screens/auth_screen.dart';
import 'package:driverguard/screens/home_screen.dart';
import 'package:driverguard/screens/home_shell.dart';
import 'package:driverguard/screens/onboarding_screen.dart';
import 'package:driverguard/screens/root_gate.dart';
import 'package:driverguard/screens/settings_screen.dart';
import 'package:driverguard/screens/stats_screen.dart';
import 'package:driverguard/store/auth_store.dart';
import 'package:driverguard/store/session_store.dart';
import 'package:provider/provider.dart';

import '../test_helpers.dart';

/// Several screens contain endless animations (pulsing halo, spinners), so
/// `pumpAndSettle` would never return — advance time explicitly instead.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUpAll(loadTestFonts);

  group('OnboardingScreen', () {
    testWidgets('walks through four slides and finishes onboarding', (tester) async {
      usePhoneScreen(tester);
      final store = makeStore();
      await tester.pumpWidget(wrapApp(store: store, child: const OnboardingScreen()));

      expect(find.text('Welcome to DriverGuard'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);

      for (final title in ['Eyes on the road', 'Help when it counts', 'Private by design']) {
        await tester.tap(find.text('Next').evaluate().isNotEmpty
            ? find.text('Next')
            : find.text('Get Started'));
        await tester.pumpAndSettle();
        expect(find.text(title), findsOneWidget);
      }

      expect(find.text('Get Started'), findsOneWidget);
      expect(store.onboardingComplete, isFalse);
      await tester.tap(find.text('Get Started'));
      await tester.pump();
      expect(store.onboardingComplete, isTrue);
    });

    testWidgets('Skip finishes immediately, and the UI follows the language',
        (tester) async {
      usePhoneScreen(tester);
      final store = makeStore();
      store.updateSettings((s) => s.copyWith(language: AppLanguage.fr));
      await tester.pumpWidget(wrapApp(store: store, child: const OnboardingScreen()));

      expect(find.text('Bienvenue sur DriverGuard'), findsOneWidget);
      await tester.tap(find.text('Passer'));
      await tester.pump();
      expect(store.onboardingComplete, isTrue);
    });
  });

  group('AuthScreen', () {
    Future<FakeAccountService> pumpAuth(WidgetTester tester) async {
      usePhoneScreen(tester);
      final account = FakeAccountService();
      await tester.pumpWidget(wrapApp(
        store: makeStore(),
        account: account,
        child: const AuthScreen(),
      ));
      return account;
    }

    testWidgets('validates the phone number and password before calling the backend',
        (tester) async {
      final account = await pumpAuth(tester);

      await tester.enterText(find.byType(TextField).at(0), '+12');
      await tester.enterText(find.byType(TextField).at(1), 'secret1');
      await tester.tap(find.text('Sign in').last);
      await tester.pump();
      expect(find.text('Enter a valid phone number, e.g. +212600000000'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(0), '+212 600 000 000');
      await tester.enterText(find.byType(TextField).at(1), '123');
      await tester.tap(find.text('Sign in').last);
      await tester.pump();
      expect(find.text('Password must be at least 6 characters.'), findsOneWidget);
      expect(account.calls, isEmpty);
    });

    testWidgets('signs in with the normalised phone number', (tester) async {
      final account = await pumpAuth(tester);

      await tester.enterText(find.byType(TextField).at(0), '+212 600 000 000');
      await tester.enterText(find.byType(TextField).at(1), 'secret1');
      await tester.tap(find.text('Sign in').last);
      await tester.pump();
      expect(account.calls, ['signIn:+212600000000:secret1']);
    });

    Future<void> fillValid(WidgetTester tester, {String password = 'secret1'}) async {
      await tester.enterText(find.byType(TextField).at(0), '+212 600 000 000');
      await tester.enterText(find.byType(TextField).at(1), password);
    }

    testWidgets('shows backend errors and clears them when typing', (tester) async {
      final account = await pumpAuth(tester);
      account.signInError = const AuthException('Invalid login credentials');

      await fillValid(tester);
      await tester.tap(find.text('Sign in').last);
      await tester.pump();
      await tester.pump();
      expect(find.text('Invalid login credentials'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(1), 'secret12');
      await tester.pump();
      expect(find.text('Invalid login credentials'), findsNothing);
    });

    testWidgets('an unreachable server gives a friendly message, not a stack of exception text',
        (tester) async {
      final account = await pumpAuth(tester);
      account.signInError = const SocketException(
        "Failed host lookup: 'example.supabase.co' (OS Error: No address associated with hostname, errno = 7)",
      );

      await fillValid(tester);
      await tester.tap(find.text('Sign in').last);
      await tester.pump();
      await tester.pump();
      expect(
        find.text("Can't reach the server. Check your internet connection and try again."),
        findsOneWidget,
      );
      expect(find.textContaining('SocketException'), findsNothing);
      expect(find.textContaining('Failed host lookup'), findsNothing);
    });

    testWidgets('switches between sign-in, sign-up and reset modes', (tester) async {
      final account = await pumpAuth(tester);
      expect(find.text('Sign in with your phone number and password.'), findsOneWidget);

      await tester.tap(find.text('New here? Create an account'));
      await tester.pump();
      expect(find.text('Create account'), findsOneWidget);
      await fillValid(tester);
      await tester.tap(find.text('Create account'));
      await tester.pump();
      await tester.pump();
      expect(account.calls.single, 'signUp:+212600000000:secret1');
      // The fake returns no session, i.e. phone confirmation is still on.
      expect(find.textContaining('Confirm phone'), findsOneWidget);

      await tester.tap(find.text('Back to sign in'));
      await tester.pump();
      await tester.tap(find.text('Forgot password?'));
      await tester.pump();
      expect(find.text('New password'), findsOneWidget);
      expect(find.text('Reset password'), findsOneWidget);
    });

    testWidgets('a completed reset returns to sign-in and confirms', (tester) async {
      final account = await pumpAuth(tester);
      await tester.tap(find.text('Forgot password?'));
      await tester.pump();
      await fillValid(tester, password: 'brandnew');
      await tester.tap(find.text('Reset password'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(account.calls.single, 'reset:+212600000000:brandnew');
      expect(find.text('Password reset'), findsOneWidget); // dialog title
      expect(find.text('Sign in with your new password.'), findsOneWidget);

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.text('Sign in with your phone number and password.'), findsOneWidget);
    });
  });

  group('HomeScreen', () {
    testWidgets('empty state', (tester) async {
      usePhoneScreen(tester);
      await tester.pumpWidget(wrapApp(store: makeStore(), child: const HomeScreen()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('DriverGuard'), findsOneWidget);
      expect(find.text('Start'), findsOneWidget);
      expect(find.text('No sessions yet. Tap start to begin monitoring.'), findsOneWidget);
      expect(find.text('Total sessions'), findsOneWidget);
    });

    testWidgets('summarises the last session and totals', (tester) async {
      usePhoneScreen(tester);
      final store = makeStore();
      store.replaceHistory([
        session(
          id: 'new',
          riskScore: 72,
          events: [
            event(type: EventType.fatigue),
            event(type: EventType.drowsy),
            event(type: EventType.drowsy),
          ],
        ),
        session(id: 'old', riskScore: 5, events: [event(type: EventType.drowsy)]),
      ]);
      await tester.pumpWidget(wrapApp(store: store, child: const HomeScreen()));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('72'), findsOneWidget); // risk score of the LAST session
      expect(find.text('Fatigue'), findsOneWidget); // status badge for risk >= 60
      expect(find.text('2'), findsWidgets); // sessions total / drowsy events
      expect(find.text('4'), findsOneWidget); // total events across history
      expect(find.text('No sessions yet. Tap start to begin monitoring.'), findsNothing);
    });

    test('deriveLevel thresholds are 30 and 60', () {
      expect(deriveLevel(0), AlertLevel.safe);
      expect(deriveLevel(29), AlertLevel.safe);
      expect(deriveLevel(30), AlertLevel.warning);
      expect(deriveLevel(59), AlertLevel.warning);
      expect(deriveLevel(60), AlertLevel.danger);
    });

    testWidgets('Start opens the Monitor route', (tester) async {
      usePhoneScreen(tester);
      await tester.pumpWidget(wrapApp(
        store: makeStore(),
        onGenerateRoute: (s) => MaterialPageRoute<void>(
          settings: s,
          builder: (_) => Scaffold(body: Text('route:${s.name}')),
        ),
        child: const HomeScreen(),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('route:${AppRoutes.monitor}'), findsOneWidget);
    });
  });

  group('StatsScreen', () {
    testWidgets('empty state', (tester) async {
      usePhoneScreen(tester);
      await tester.pumpWidget(wrapApp(store: makeStore(), child: const StatsScreen()));
      expect(find.text('No data yet'), findsOneWidget);
      expect(find.text('Start a monitoring session to see your stats here.'), findsOneWidget);
    });

    testWidgets('shows the newest session and lets you pick a previous one',
        (tester) async {
      usePhoneScreen(tester);
      final store = makeStore();
      store.replaceHistory([
        session(
          id: 'newest-id',
          startedAt: DateTime(2026, 5, 2, 9).millisecondsSinceEpoch,
          riskScore: 45,
          averageBlinkRate: 14.25,
          averageEar: 0.3125,
          maxPerclos: 0.2,
          events: [event(type: EventType.fatigue), event(type: EventType.drowsy)],
        ),
        session(
          id: 'older-id',
          startedAt: DateTime(2026, 5, 1, 9).millisecondsSinceEpoch,
          riskScore: 5,
        ),
      ]);
      await tester.pumpWidget(wrapApp(store: store, child: const StatsScreen()));
      await tester.pump();

      expect(find.text('Session stats'), findsOneWidget);
      expect(find.text('45'), findsOneWidget); // risk ring
      expect(find.bySemanticsLabel('Risk 45 / 100'), findsOneWidget);
      expect(find.text('0.313'), findsOneWidget); // avg EAR (3 decimals)
      expect(find.text('20.0%'), findsOneWidget); // max PERCLOS
      expect(find.text('newest-id'), findsOneWidget);
      expect(find.text('Previous sessions · 2'), findsOneWidget);

      final older = find.text('1 May · 09:00');
      await tester.ensureVisible(older);
      await tester.pump();
      await tester.tap(older);
      await tester.pump();
      expect(find.text('older-id'), findsOneWidget);
      expect(find.text('5'), findsOneWidget); // risk ring
      expect(find.bySemanticsLabel('Risk 5 / 100'), findsOneWidget);
    });

    testWidgets('trash button -> confirm dialog -> history cleared', (tester) async {
      usePhoneScreen(tester);
      final store = makeStore();
      store.replaceHistory([session()]);
      await tester.pumpWidget(wrapApp(store: store, child: const StatsScreen()));
      await tester.pump();

      final trash = find.byKey(kClearHistoryKey);
      await tester.ensureVisible(trash);
      await tester.pumpAndSettle();
      await tester.tap(trash);
      await tester.pumpAndSettle();
      expect(find.text('Clear all sessions?'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(store.history, isNotEmpty);

      await tester.tap(trash);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(store.history, isEmpty);
      expect(find.text('No data yet'), findsOneWidget);
    });
  });

  group('SettingsScreen', () {
    late SessionStore store;
    late FakeAccountService account;

    Future<void> pumpSettings(WidgetTester tester, {Session? signedIn}) async {
      usePhoneScreen(tester);
      store = makeStore();
      account = FakeAccountService();
      await tester.pumpWidget(wrapApp(
        store: store,
        account: account,
        auth: makeAuth(session: signedIn ?? fakeSession()),
        child: const SettingsScreen(),
      ));
      await tester.pump();
    }

    Future<void> tapText(WidgetTester tester, String text) async {
      final finder = find.text(text);
      await tester.ensureVisible(finder);
      await tester.pump();
      await tester.tap(finder);
      await tester.pump();
    }

    testWidgets('segmented controls write to the store', (tester) async {
      await pumpSettings(tester);

      await tapText(tester, 'Light');
      expect(store.settings.theme, ThemePreference.light);
      await tapText(tester, 'High');
      expect(store.settings.sensitivity, Sensitivity.high);
      await tapText(tester, 'Chime');
      expect(store.settings.alertSound, AlertSound.chime);
      await tapText(tester, '30m');
      expect(store.settings.reminderMinutes, 30);
      await tapText(tester, 'Off');
      expect(store.settings.reminderMinutes, 0);
    });

    testWidgets('switching the language re-renders in French', (tester) async {
      await pumpSettings(tester);
      expect(find.text('Preferences'), findsOneWidget);

      await tapText(tester, 'Français');
      expect(store.settings.language, AppLanguage.fr);
      expect(find.text('Préférences'), findsOneWidget);
      expect(find.text('Réglages'), findsOneWidget);
    });

    testWidgets('the mute switch mutes alerts immediately (and persists)',
        (tester) async {
      await pumpSettings(tester);
      final muteSwitch = find.byType(Switch).last;
      await tester.ensureVisible(muteSwitch);
      await tester.pump();
      await tester.tap(muteSwitch);
      await tester.pump();

      expect(store.settings.mute, isTrue);
      expect(store.isMuted, isTrue);
    });

    testWidgets('auto-start switch is wired to the setting', (tester) async {
      await pumpSettings(tester);
      final autoStart = find.byType(Switch).first;
      await tester.ensureVisible(autoStart);
      await tester.pump();
      await tester.tap(autoStart);
      await tester.pump();
      expect(store.settings.autoStartOnCharging, isTrue);
    });

    testWidgets('emergency contacts are saved when a field loses focus',
        (tester) async {
      await pumpSettings(tester);
      final first = find.byType(TextField).at(0);
      await tester.ensureVisible(first);
      await tester.pump();

      await tester.enterText(first, '+212600111222');
      expect(store.settings.emergencyContacts, isEmpty, reason: 'not committed yet');

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      expect(store.settings.emergencyContacts, ['+212600111222']);

      // Second slot, with stray whitespace; blank slots are dropped.
      final second = find.byType(TextField).at(1);
      await tester.ensureVisible(second);
      await tester.pump();
      await tester.enterText(second, '  +212600333444  ');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      expect(store.settings.emergencyContacts, ['+212600111222', '+212600333444']);
    });

    testWidgets('the SOS number defaults to 19 and is editable', (tester) async {
      await pumpSettings(tester);
      final sos = find.byType(TextField).at(3);
      await tester.ensureVisible(sos);
      await tester.pump();
      expect(tester.widget<TextField>(sos).controller!.text, '19');

      await tester.enterText(sos, '112');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      expect(store.settings.sosNumber, '112');
    });

    testWidgets('contacts pulled from the cloud appear in the fields', (tester) async {
      await pumpSettings(tester);
      store.mergeRemoteSettings({
        'emergencyContacts': ['+212699999999'],
        'sosNumber': '15',
      });
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byType(TextField).at(0)).controller!.text,
        '+212699999999',
      );
      expect(tester.widget<TextField>(find.byType(TextField).at(3)).controller!.text, '15');
    });

    testWidgets('account section shows the phone and logs out', (tester) async {
      await pumpSettings(tester, signedIn: fakeSession(phone: '212655443322'));
      expect(find.textContaining('Signed in as 212655443322.'), findsOneWidget);

      await tapText(tester, 'Log out');
      expect(account.calls, ['signOut']);
    });

    testWidgets('the account section is hidden in SKIP_AUTH developer mode', (tester) async {
      usePhoneScreen(tester);
      await tester.pumpWidget(wrapApp(
        store: makeStore(),
        auth: makeAuth(guest: true),
        child: const SettingsScreen(),
      ));
      await tester.pump();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -6000));
      await tester.pump();
      expect(find.text('Log out'), findsNothing);
      expect(find.text('Delete account'), findsNothing);
    });

    testWidgets('deleting the account needs confirmation', (tester) async {
      await pumpSettings(tester);
      await tapText(tester, 'Delete account');
      await tester.pumpAndSettle();
      expect(find.text('Delete account?'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(account.calls, isEmpty);

      await tapText(tester, 'Delete account');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(account.calls, ['deleteAccount']);
    });
  });

  group('HomeShell', () {
    testWidgets('tabs switch between Home, Stats and Settings', (tester) async {
      usePhoneScreen(tester);
      await tester.pumpWidget(wrapApp(
        store: makeStore(),
        auth: makeAuth(session: fakeSession()),
        child: const HomeShell(),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Start'), findsOneWidget);

      await tester.tap(find.text('Stats'));
      await tester.pump();
      expect(find.text('No data yet'), findsOneWidget);

      await tester.tap(find.text('Settings'));
      await tester.pump();
      expect(find.text('Preferences'), findsOneWidget);

      await tester.tap(find.text('Home'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Start'), findsOneWidget);
    });
  });

  group('RootGate', () {
    Widget gate(SessionStore store, AuthStore auth) =>
        wrapApp(store: store, auth: auth, child: const RootGate());

    testWidgets('shows a spinner until the store is hydrated', (tester) async {
      final store = SessionStore(); // not hydrated yet
      await tester.pumpWidget(gate(store, makeAuth()));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      store.hydrate();
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(OnboardingScreen), findsOneWidget);
    });

    testWidgets('onboarding -> sign in -> app, following the stores', (tester) async {
      usePhoneScreen(tester);
      final store = makeStore();
      final authChanges = StreamController<AuthState>.broadcast();
      addTearDown(authChanges.close);
      final auth = AuthStore(initialSession: null, authChanges: authChanges.stream);

      await tester.pumpWidget(gate(store, auth));
      expect(find.byType(OnboardingScreen), findsOneWidget);

      store.setOnboardingComplete(true);
      await tester.pump();
      expect(find.byType(AuthScreen), findsOneWidget);

      authChanges.add(AuthState(AuthChangeEvent.signedIn, fakeSession()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(HomeShell), findsOneWidget);
      expect(find.byType(AuthScreen), findsNothing);

      authChanges.add(AuthState(AuthChangeEvent.signedOut, null));
      await tester.pump();
      expect(find.byType(AuthScreen), findsOneWidget);
    });

    testWidgets('SKIP_AUTH developer mode shows the app without a session', (tester) async {
      usePhoneScreen(tester);
      final store = makeStore()..setOnboardingComplete(true);
      await tester.pumpWidget(gate(store, makeAuth(guest: true)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(HomeShell), findsOneWidget);
      expect(find.byType(AuthScreen), findsNothing);
    });

    testWidgets('a restored session goes straight to the app', (tester) async {
      usePhoneScreen(tester);
      final store = makeStore()..setOnboardingComplete(true);
      await tester.pumpWidget(gate(store, makeAuth(session: fakeSession())));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(HomeShell), findsOneWidget);
    });
  });

  group('AuthStore', () {
    test('runs onSignedIn for a restored session and on sign-in events', () async {
      final events = StreamController<AuthState>.broadcast();
      addTearDown(events.close);
      var signedIn = 0;
      var refreshed = 0;
      final auth = AuthStore(
        initialSession: fakeSession(),
        authChanges: events.stream,
        onSignedIn: () => signedIn++,
        onTokenRefreshed: () => refreshed++,
      );
      expect(signedIn, 1, reason: 'restored session triggers the login-time pull');

      events.add(AuthState(AuthChangeEvent.signedIn, fakeSession()));
      await pumpEventQueue();
      expect(signedIn, 2);

      events.add(AuthState(AuthChangeEvent.tokenRefreshed, fakeSession()));
      await pumpEventQueue();
      expect(refreshed, 1);
      expect(signedIn, 2);

      events.add(AuthState(AuthChangeEvent.signedOut, null));
      await pumpEventQueue();
      expect(auth.session, isNull);
      expect(signedIn, 2, reason: 'sign-out must not pull');
      auth.dispose();
    });
  });

  group('DriverGuardApp', () {
    Future<MaterialApp> pumpApp(WidgetTester tester, SessionStore store) async {
      usePhoneScreen(tester);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<SessionStore>.value(value: store),
          ChangeNotifierProvider<AuthStore>.value(value: makeAuth()),
          Provider.value(value: FakeAccountService()),
        ],
        child: DriverGuardApp(routeTracker: RouteTracker()),
      ));
      await tester.pump();
      return tester.widget<MaterialApp>(find.byType(MaterialApp));
    }

    testWidgets('applies the theme preference and language from the settings',
        (tester) async {
      final store = makeStore();
      var app = await pumpApp(tester, store);
      expect(app.themeMode, ThemeMode.system);
      expect(app.locale, const Locale('en'));

      store.updateSettings((s) => s.copyWith(
            theme: ThemePreference.dark,
            language: AppLanguage.fr,
          ));
      await tester.pump();
      app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.dark);
      expect(app.locale, const Locale('fr'));

      store.updateSettings((s) => s.copyWith(theme: ThemePreference.light));
      await tester.pump();
      expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode, ThemeMode.light);
    });

    testWidgets('starts on onboarding for a fresh install', (tester) async {
      await pumpApp(tester, makeStore());
      expect(find.text('Welcome to DriverGuard'), findsOneWidget);
    });
  });
}
