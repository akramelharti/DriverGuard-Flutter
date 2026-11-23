import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../store/auth_store.dart';
import '../store/session_store.dart';
import '../theme/app_colors.dart';
import 'auth_screen.dart';
import 'home_shell.dart';
import 'onboarding_screen.dart';

/// Chooses what to show, exactly like the conditional `Stack.Navigator` in
/// `RootNavigator.tsx`:
///
/// 1. still loading (auth restore / store hydration) -> spinner
/// 2. onboarding not finished -> Onboarding
/// 3. signed in -> the tabbed app (Monitor is pushed on top of it)
/// 4. otherwise -> Auth
class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final initializing = context.select<AuthStore, bool>((a) => a.initializing);
    final signedIn = context.select<AuthStore, bool>((a) => a.isSignedIn);
    final hydrated = context.select<SessionStore, bool>((s) => s.hasHydrated);
    final onboarded =
        context.select<SessionStore, bool>((s) => s.onboardingComplete);

    if (initializing || !hydrated) {
      return ColoredBox(
        color: c.background,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    if (!onboarded) {
      return const OnboardingScreen();
    }
    return signedIn ? const HomeShell() : const AuthScreen();
  }
}
