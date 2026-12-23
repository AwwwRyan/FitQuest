import 'package:google_sign_in/google_sign_in.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/env.dart';

part 'auth_repository.g.dart';

/// The account that connected Health Connect on this phone (D-092). Cleared on sign-out.
const healthConnectUidKey = 'health_connect_uid';

@Riverpod(keepAlive: true)
SupabaseClient supabase(Ref ref) => Supabase.instance.client;

/// Current Supabase session (null = signed out). Emits on every auth change.
@Riverpod(keepAlive: true)
Stream<Session?> authSession(Ref ref) async* {
  final auth = ref.watch(supabaseProvider).auth;
  yield auth.currentSession;
  yield* auth.onAuthStateChange.map((e) => e.session);
}

class SignInCancelled implements Exception {
  const SignInCancelled();
}

class AuthRepository {
  AuthRepository(this._client);
  final SupabaseClient _client;
  static bool _googleReady = false;

  /// Native Google Sign-In, exchanged with Supabase via signInWithIdToken (D-004).
  Future<void> signInWithGoogle() async {
    final google = GoogleSignIn.instance;
    if (!_googleReady) {
      await google.initialize(serverClientId: Env.googleWebClientId);
      _googleReady = true;
    }
    final GoogleSignInAccount account;
    try {
      account = await google.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) throw const SignInCancelled();
      rethrow;
    }
    final idToken = account.authentication.idToken;
    if (idToken == null) throw StateError('Google returned no ID token');
    await _client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
    );
  }

  Future<void> signOut() async {
    await SharedPreferencesAsync().remove(healthConnectUidKey); // the next account connects for itself
    await _client.auth.signOut();
    if (_googleReady) await GoogleSignIn.instance.signOut();
  }

  /// Server-side delete (Edge Function: photos, then the auth user; rows cascade). Throws on failure.
  Future<void> deleteAccount() async {
    await _client.functions.invoke('delete-account');
    await SharedPreferencesAsync().remove(healthConnectUidKey);
    // The user no longer exists, so only clear the local session.
    await _client.auth.signOut(scope: SignOutScope.local);
    if (_googleReady) await GoogleSignIn.instance.signOut();
  }
}

@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) =>
    AuthRepository(ref.watch(supabaseProvider));
