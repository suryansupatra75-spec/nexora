import 'dart:async';

import '../domain/auth_models.dart';

/// Deterministic in-memory AuthRepository for offline preview mode and tests.
/// Replace with SupabaseAuthRepository once project credentials are configured.
class InMemoryAuthRepository implements AuthRepository {
  InMemoryAuthRepository({AuthUser? initialUser}) : _currentUser = initialUser;

  final Map<String, ({AuthUser user, String password})> _accounts = {};
  final _controller = StreamController<AuthUser?>.broadcast();
  AuthUser? _currentUser;

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Stream<AuthUser?> get authStateChanges => _controller.stream;

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    final key = email.trim().toLowerCase();
    final record = _accounts[key];
    if (record == null || record.password != password) {
      throw const AuthFailure('Invalid email or password.');
    }
    _currentUser = record.user;
    _controller.add(_currentUser);
    return record.user;
  }

  @override
  Future<AuthUser> signUp({
    required String displayName,
    required String email,
    required String password,
  }) async {
    final key = email.trim().toLowerCase();
    if (_accounts.containsKey(key)) {
      throw const AuthFailure('An account with this email already exists.');
    }
    final user = AuthUser(
      id: 'local-${_accounts.length + 1}',
      email: key,
      displayName: displayName.trim(),
    );
    _accounts[key] = (user: user, password: password);
    _currentUser = user;
    _controller.add(_currentUser);
    return user;
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {
    // Always succeed silently to avoid user enumeration.
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }

  @override
  Future<void> deleteAccount() async {
    final active = _currentUser;
    if (active != null) {
      _accounts.remove(active.email);
    }
    _currentUser = null;
    _controller.add(null);
  }

  @override
  void dispose() {
    _controller.close();
  }
}
