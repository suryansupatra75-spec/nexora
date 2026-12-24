/// Authenticated user identity (no passwords or private tokens stored here).
class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.displayName,
  });

  final String id;
  final String email;
  final String displayName;
}

/// Safe user-facing authentication error.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Backend-agnostic authentication boundary (Supabase Auth adapter attaches here).
abstract class AuthRepository {
  AuthUser? get currentUser;
  Stream<AuthUser?> get authStateChanges;

  Future<AuthUser> signIn({
    required String email,
    required String password,
  });

  Future<AuthUser> signUp({
    required String displayName,
    required String email,
    required String password,
  });

  Future<void> sendPasswordReset({required String email});
  Future<void> signOut();
  Future<void> deleteAccount();
  void dispose();
}
