import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'config/app_config.dart';
import 'navigation/app_navigator.dart';
import 'services/account_service.dart';
import 'services/auto_start_service.dart';
import 'services/notification_service.dart';
import 'services/sync_service.dart';
import 'store/auth_store.dart';
import 'store/session_store.dart';

/// App entry point (port of `index.ts` / `App.tsx`).
///
/// Wiring, in order: local persistence -> Supabase -> cloud sync -> auth store
/// -> background helpers (reminders, auto-start on charging) -> UI.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // The app is portrait-only, drawn edge to edge.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Local state (history, settings, onboarding flag).
  final prefs = await SharedPreferences.getInstance();
  final store = SessionStore(prefs: prefs)..hydrate();

  // Backend. The key is the public anon key; Row-Level Security protects data.
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabaseAnonKey,
    authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
  );
  final client = Supabase.instance.client;

  final sync = SyncService(client: client, store: store);
  final account = AccountService(client: client, store: store);
  final auth = AuthStore(
    initialSession: client.auth.currentSession,
    authChanges: client.auth.onAuthStateChange,
    // On login: pull cloud settings + sessions, then push local-only ones up.
    onSignedIn: () => unawaited(sync.onSignedIn()),
    onTokenRefreshed: () => unawaited(sync.syncAllSessions()),
    guestMode: AppConfig.skipAuth,
  );

  // Background helpers.
  final routeTracker = RouteTracker();
  ReminderScheduler(
    store: store,
    notifications: NotificationService(),
  ).start();
  AutoStartService(
    store: store,
    auth: auth,
    navigatorKey: navigatorKey,
    routes: routeTracker,
  ).start();

  if (kDebugMode) {
    debugPrint('[DriverGuard] started (signed in: ${auth.session != null})');
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SessionStore>.value(value: store),
        ChangeNotifierProvider<AuthStore>.value(value: auth),
        Provider<SyncService>.value(value: sync),
        Provider<AccountService>.value(value: account),
      ],
      child: DriverGuardApp(routeTracker: routeTracker),
    ),
  );
}
