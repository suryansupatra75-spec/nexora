import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

import '../domain/auth_models.dart';

/// Supabase-backed implementation of [AuthRepository].
///
/// Uses only the public `anon` key on the client. Account deletion delegates
/// strictly to the `delete-account` Edge Function after JWT verification.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository({
    required this.client,
    this.onSignOut,
    this.onDeleteAccount,
  }) {
    _controller = StreamController<AuthUser?>.broadcast();
    _subscription = client.auth.onAuthStateChange.listen((authState) {
      if (_controller.isClosed) return;
      _controller.add(_mapUser(authState.session?.user));
    });
  }

  final SupabaseClient client;
  final Future<void> Function()? onSignOut;
  final Future<void> Function()? onDeleteAccount;

  late final StreamController<AuthUser?> _controller;
  late final StreamSubscription<AuthState> _subscription;

  @override
  AuthUser? get currentUser => _mapUser(client.auth.currentUser);

  @override
  Stream<AuthUser?> get authStateChanges => _controller.stream;

  AuthUser? _mapUser(User? user) {
    if (user == null) return null;
    final rawName = user.userMetadata?['display_name'];
    final displayName = rawName is String && rawName.trim().isNotEmpty
        ? rawName.trim()
        : 'NEXORA Member';
    return AuthUser(
      id: user.id,
      email: user.email ?? '',
      displayName: displayName,
    );
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = _mapUser(response.user);
      if (user == null) {
        throw const AuthFailure('Could not sign in. Please try again.');
      }
      if (!_controller.isClosed) _controller.add(user);
      return user;
    } on AuthException catch (error) {
      throw AuthFailure(error.message);
    } catch (_) {
      throw const AuthFailure('Unable to reach authentication service.');
    }
  }

  @override
  Future<AuthUser> signUp({
    required String displayName,
    required String email,
    required String password,
  }) async {
    try {
      final cleanName = displayName.trim();
      final response = await client.auth.signUp(
        email: email.trim(),
        password: password,
        data: <String, dynamic>{'display_name': cleanName},
      );
      final user = _mapUser(response.user);
      if (response.session == null || user == null) {
        throw const AuthFailure(
          'Account created. Check your email to confirm before signing in.',
        );
      }
      if (!_controller.isClosed) _controller.add(user);
      return user;
    } on AuthFailure {
      rethrow;
    } on AuthException catch (error) {
      throw AuthFailure(error.message);
    } catch (_) {
      throw const AuthFailure('Unable to create account right now.');
    }
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {
    try {
      await client.auth.resetPasswordForEmail(email.trim());
    } on AuthException catch (error) {
      throw AuthFailure(error.message);
    } catch (_) {
      throw const AuthFailure('Unable to send password reset email.');
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await onSignOut?.call();
    } finally {
      await client.auth.signOut();
      if (!_controller.isClosed) _controller.add(null);
    }
  }

  @override
  Future<void> deleteAccount() async {
    try {
      final response = await client.functions.invoke('delete-account');
      if (response.status < 200 || response.status >= 300) {
        throw const AuthFailure('Failed to delete account. Please try again.');
      }
      try {
        await onDeleteAccount?.call();
      } finally {
        await client.auth.signOut(scope: SignOutScope.local);
        if (!_controller.isClosed) _controller.add(null);
      }
    } on AuthFailure {
      rethrow;
    } on FunctionException {
      throw const AuthFailure('Failed to delete account. Please try again.');
    } catch (_) {
      throw const AuthFailure('Unable to delete account right now.');
    }
  }

  @override
  void dispose() {
    _subscription.cancel();
    _controller.close();
  }
}
