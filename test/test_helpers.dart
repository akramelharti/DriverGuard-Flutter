import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:driverguard/models/drive_session.dart';
import 'package:driverguard/models/drowsiness_event.dart';
import 'package:driverguard/models/enums.dart';
import 'package:driverguard/services/account_service.dart';
import 'package:driverguard/store/auth_store.dart';
import 'package:driverguard/store/session_store.dart';
import 'package:driverguard/theme/app_colors.dart';
import 'package:driverguard/theme/app_theme.dart';

/// A hydrated, in-memory store (no SharedPreferences) with an injectable clock.
SessionStore makeStore({int Function()? clock}) =>
    SessionStore(clock: clock)..hydrate();

/// Signed-out auth store (no Supabase involved).
AuthStore makeAuth({Session? session, bool guest = false}) => AuthStore(
      initialSession: session,
      authChanges: const Stream<AuthState>.empty(),
      guestMode: guest,
    );

/// A throw-away Supabase session for "signed in" widget tests.
Session fakeSession({String phone = '212600000000'}) => Session(
      accessToken: 'access',
      tokenType: 'bearer',
      user: User(
        id: 'user-1',
        appMetadata: const {},
        userMetadata: const {},
        aud: 'authenticated',
        createdAt: '2026-01-01T00:00:00Z',
        phone: phone,
      ),
    );

/// Records calls instead of talking to Supabase.
class FakeAccountService implements AccountService {
  final List<String> calls = [];
  Object? signInError;

  @override
  Future<AuthResponse> signIn(String phone, String password) async {
    calls.add('signIn:$phone:$password');
    final error = signInError;
    if (error != null) {
      throw error;
    }
    return AuthResponse();
  }

  @override
  Future<AuthResponse> signUp(String phone, String password) async {
    calls.add('signUp:$phone:$password');
    return AuthResponse();
  }

  @override
  Future<void> resetPassword(String phone, String newPassword) async {
    calls.add('reset:$phone:$newPassword');
  }

  @override
  Future<void> signOut() async {
    calls.add('signOut');
  }

  @override
  Future<void> deleteAccount() async {
    calls.add('deleteAccount');
  }
}

/// Loads the app's bundled Inter / Inter Display fonts (and Roboto from the
/// Flutter SDK as a fallback), so widget tests measure text like a phone does.
/// Without them flutter_test falls back to the blocky "Ahem" font whose glyphs
/// are far wider than real text, which produces layout overflows that never
/// happen on a device.
Future<void> loadTestFonts() async {
  Future<void> loadFamily(String family, List<String> files) async {
    final loader = FontLoader(family);
    var any = false;
    for (final path in files) {
      final file = File(path);
      if (file.existsSync()) {
        any = true;
        loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
      }
    }
    if (any) {
      await loader.load();
    }
  }

  // Tests run with the package root as the working directory.
  await loadFamily('Inter', [
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold'])
      'assets/fonts/Inter-$w.ttf',
  ]);
  await loadFamily('InterDisplay', [
    for (final w in ['Light', 'Medium', 'SemiBold', 'Bold'])
      'assets/fonts/InterDisplay-$w.ttf',
  ]);

  var root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) {
    // .../flutter/bin/cache/artifacts/engine/<platform>/flutter_tester(.exe)
    var dir = File(Platform.resolvedExecutable).parent;
    for (var i = 0; i < 5; i++) {
      dir = dir.parent;
    }
    root = dir.path;
  }
  final fonts = Directory([root, 'bin', 'cache', 'artifacts', 'material_fonts'].join(Platform.pathSeparator));
  if (!fonts.existsSync()) {
    return; // fall back to Ahem; layout assertions may be pessimistic
  }
  final loader = FontLoader('Roboto');
  for (final name in ['regular', 'medium', 'bold', 'light', 'black']) {
    final file = File('${fonts.path}${Platform.pathSeparator}roboto-$name.ttf');
    if (file.existsSync()) {
      final bytes = file.readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(Uint8List.fromList(bytes))));
    }
  }
  await loader.load();
}

/// Use a phone-sized logical screen (360 x 780) instead of the 800 x 600 default.
void usePhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
}

/// Wraps [child] in the providers + themed MaterialApp the screens expect.
Widget wrapApp({
  required SessionStore store,
  required Widget child,
  AuthStore? auth,
  AccountService? account,
  bool dark = true,
  RouteFactory? onGenerateRoute,
  List<NavigatorObserver> observers = const [],
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<SessionStore>.value(value: store),
      ChangeNotifierProvider<AuthStore>.value(value: auth ?? makeAuth()),
      Provider<AccountService>.value(value: account ?? FakeAccountService()),
    ],
    child: MaterialApp(
      theme: buildAppTheme(
        dark ? AppColors.dark : AppColors.light,
        dark ? Brightness.dark : Brightness.light,
      ),
      // The real tabs live inside HomeShell's Scaffold; give isolated screens
      // the same Material ancestor (text style + ink).
      home: Material(color: Colors.transparent, child: child),
      onGenerateRoute: onGenerateRoute,
      navigatorObservers: observers,
    ),
  );
}

DrowsinessEvent event({
  required EventType type,
  int timestamp = 0,
  double ear = 0.2,
  double perclos = 0.1,
  int durationMs = 0,
  String id = 'e',
}) =>
    DrowsinessEvent(
      id: id,
      timestamp: timestamp,
      type: type,
      earValue: ear,
      perclosValue: perclos,
      durationMs: durationMs,
    );

DriveSession session({
  String id = 's1',
  int startedAt = 1000000,
  int durationMs = 60000,
  List<DrowsinessEvent> events = const [],
  int riskScore = 10,
  double averageBlinkRate = 15,
  double averageEar = 0.31,
  double maxPerclos = 0.05,
}) =>
    DriveSession(
      id: id,
      startedAt: startedAt,
      endedAt: startedAt + durationMs,
      durationMs: durationMs,
      events: events,
      averageBlinkRate: averageBlinkRate,
      averageEar: averageEar,
      maxPerclos: maxPerclos,
      riskScore: riskScore,
    );
