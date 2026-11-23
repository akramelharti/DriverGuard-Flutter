import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Port of `src/store/authStore.ts`.
///
/// Mirrors the Supabase auth session. [onSignedIn] runs on login / app start
/// with a stored session (pull cloud settings + sessions); [onTokenRefreshed]
/// re-pushes local sessions, exactly like the RN `onAuthStateChange` handler.
class AuthStore extends ChangeNotifier {
  AuthStore({
    required Session? initialSession,
    required Stream<AuthState> authChanges,
    this.onSignedIn,
    this.onTokenRefreshed,
    this.guestMode = false,
  })  : session = initialSession,
        initializing = false {
    _sub = authChanges.listen(_onAuthChange);
    // In JS the first `INITIAL_SESSION` event reaches new listeners. In Dart
    // that event fires inside `Supabase.initialize()`, before we subscribe, so
    // trigger the login-time pull ourselves for an already-restored session.
    if (initialSession != null) {
      onSignedIn?.call();
    }
  }

  /// Current Supabase session, or null when signed out.
  Session? session;

  /// True until the persisted session has been read. (With `supabase_flutter`
  /// the session is restored before the app starts, so this is false from the
  /// first frame; the flag is kept for parity with the RN store.)
  bool initializing;

  final VoidCallback? onSignedIn;
  final VoidCallback? onTokenRefreshed;

  /// Developer mode (`--dart-define=SKIP_AUTH=true`): behave as signed in without
  /// a Supabase session. Cloud sync is skipped because there is no user id.
  final bool guestMode;

  /// True when the app should show its signed-in UI.
  bool get isSignedIn => guestMode || session != null;

  StreamSubscription<AuthState>? _sub;

  void _onAuthChange(AuthState state) {
    session = state.session;
    initializing = false;
    notifyListeners();

    final event = state.event;
    if ((event == AuthChangeEvent.signedIn ||
            event == AuthChangeEvent.initialSession) &&
        state.session != null) {
      onSignedIn?.call();
    } else if (event == AuthChangeEvent.tokenRefreshed) {
      onTokenRefreshed?.call();
    }
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }
}
