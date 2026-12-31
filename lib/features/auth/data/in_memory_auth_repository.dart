import 'dart:async';

import 'package:uuid/uuid.dart';

import '../../../core/storage/local_store.dart';
import '../domain/auth_models.dart';

/// Deterministic in-memory AuthRepository for offline preview mode and tests.
/// Persists only password-free session metadata (`auth_session`) via
/// [LocalStore] so app restarts stay signed in without storing plaintext
/// passwords on disk. Replace with SupabaseAuthRepository once configured.
class InMemoryAuthRepository implements AuthRepository {
  InMemoryAuthRepository({
    AuthUser? initialUser,
    LocalStore? localStore,
    this.onBeforeClearSession,
    this.onSignOut,
    this.onDeleteAccount,
  })  : _currentUser = initialUser,
        _localStore = localStore;

  static const String sessionStorageKey = 'auth_session';

  final LocalStore? _localStore;
  final Future<void> Function()? onBeforeClearSession;
  final Future<void> Function()? onSignOut;
  final Future<void> Function()? onDeleteAccount;
  final Map<String, ({AuthUser user, String password})> _accounts = {};
  final _controller = StreamController<AuthUser?>.broadcast();
  AuthUser? _currentUser;

  /// Restores the last signed-in session from app-private storage if present.
  Future<AuthUser?> restoreSession() async {
    final store = _localStore;
    if (store == null) return _currentUser;
    final json = await store.readJson(sessionStorageKey);
    if (json == null) return _currentUser;
    final id = (json['id'] as String?)?.trim() ?? '';
    final email = (json['email'] as String?)?.trim().toLowerCase() ?? '';
    final name = (json['displayName'] as String?)?.trim() ?? '';
    if (id.isEmpty || email.isEmpty) return _currentUser;
    final restored = AuthUser(
      id: id,
      email: email,
      displayName: name.isEmpty ? 'NEXORA Member' : name,
    );
    _currentUser = restored;
    if (!_controller.isClosed) _controller.add(restored);
    return restored;
  }

  Future<void> _persistSession(AuthUser user) async {
    final store = _localStore;
    if (store == null) return;
    await store.writeJson(sessionStorageKey, {
      'id': user.id,
      'email': user.email,
      'displayName': user.displayName,
    });
  }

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
    await _persistSession(record.user);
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
      id: 'local-${const Uuid().v4().substring(0, 24)}',
      email: key,
      displayName: displayName.trim(),
    );
    _accounts[key] = (user: user, password: password);
    _currentUser = user;
    await _persistSession(user);
    _controller.add(_currentUser);
    return user;
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {
    // Always succeed silently to avoid user enumeration.
  }

  @override
  Future<void> signOut() async {
    try {
      await onBeforeClearSession?.call();
      await onSignOut?.call();
    } catch (_) {
      // Ensure local session clears even if cleanup hook fails.
    }
    _currentUser = null;
    await _localStore?.delete(sessionStorageKey);
    _controller.add(null);
  }

  @override
  Future<void> deleteAccount() async {
    try {
      await onBeforeClearSession?.call();
      await onDeleteAccount?.call();
    } catch (_) {
      // Ensure account deletion completes even if cleanup hook fails.
    }
    final active = _currentUser;
    if (active != null) {
      _accounts.remove(active.email);
      await _localStore?.delete(profileStorageKey(active.id));
      await _localStore?.delete(nearbyStorageKey(active.id));
    }
    _currentUser = null;
    final store = _localStore;
    if (store != null) {
      await store.delete(sessionStorageKey);
      await store.delete('my_profile');
      await store.delete('nearby_cache');
      await store.delete('network_state');
      await store.delete('explore_state');
    }
    _controller.add(null);
  }

  @override
  void dispose() {
    _controller.close();
  }
}
