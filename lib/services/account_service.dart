import 'dart:async';
import 'dart:io' show SocketException;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../store/session_store.dart';

/// Thin wrapper over the Supabase auth / functions calls the RN screens made
/// inline (`AuthScreen.tsx`, `SettingsScreen.tsx`). Keeping them here means
/// screens never touch the Supabase client, and tests can substitute a fake.
class AccountService {
  AccountService({required this._client, required this._store});

  final SupabaseClient _client;
  final SessionStore _store;

  /// `supabase.auth.signInWithPassword({phone, password})`.
  Future<AuthResponse> signIn(String phone, String password) =>
      _client.auth.signInWithPassword(phone: phone, password: password);

  /// `supabase.auth.signUp({phone, password})`.
  Future<AuthResponse> signUp(String phone, String password) =>
      _client.auth.signUp(phone: phone, password: password);

  /// Calls the `reset-password` edge function (demo-grade, see
  /// `supabase/functions/reset-password/index.ts`).
  Future<void> resetPassword(String phone, String newPassword) async {
    await _client.functions.invoke(
      'reset-password',
      body: {'phone': phone, 'newPassword': newPassword},
    );
  }

  Future<void> signOut() async {
    try {
      await _client.auth.signOut();
    } catch (_) {
      // The local session is already cleared; a failed server-side revoke
      // (e.g. offline) must not block logging out.
    }
  }

  /// Deletes the account via the `delete-account` edge function (needs the
  /// service-role key, so it can't run in the app). If the function is not
  /// deployed, falls back to deleting the user's synced sessions, then signs
  /// out — same sequence as the RN `confirmDelete`.
  Future<void> deleteAccount() async {
    final userId = _client.auth.currentSession?.user.id;
    try {
      await _client.functions.invoke('delete-account');
    } catch (_) {
      if (userId != null) {
        try {
          await _client.from('sessions').delete().eq('user_id', userId);
        } catch (_) {
          // Best effort.
        }
      }
    }
    _store.clearHistory();
    await signOut();
  }
}

/// True when [error] means the server could not be reached at all (no
/// connection, DNS failure, timeout) rather than the server rejecting the
/// request. The auth form shows a friendly translated message for these.
bool isNetworkError(Object error) =>
    error is SocketException ||
    error is TimeoutException ||
    error is AuthRetryableFetchException ||
    error.toString().contains('SocketException');

/// Human-readable message for an auth / edge-function / network error
/// (`err.message` in the RN screens).
String describeError(Object error) {
  if (error is AuthException) {
    return error.message;
  }
  if (error is FunctionException) {
    final details = error.details;
    if (details is Map && details['error'] != null) {
      return details['error'].toString();
    }
    if (details is String && details.isNotEmpty) {
      return details;
    }
    return error.reasonPhrase ?? 'Request failed (${error.status})';
  }
  return error.toString();
}
