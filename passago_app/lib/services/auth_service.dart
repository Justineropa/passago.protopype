import 'dart:async';

/// A signed-in driver account.
class DriverAccount {
  const DriverAccount({
    required this.uid,
    required this.name,
    required this.bodyNo,
    required this.email,
  });

  final String uid;
  final String name;
  final String bodyNo;
  final String email;
}

/// A problem the driver can understand, e.g. "Wrong email or password."
/// [message] is safe to show on screen.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Accounts for drivers. The screens only talk to this interface, so the
/// real Firebase version ([FirebaseAuthService]) and the in-memory test
/// version can be swapped.
abstract class AuthService {
  /// The driver who is still signed in from last time, or null.
  Future<DriverAccount?> restoreSession();

  Future<DriverAccount> signUp({
    required String name,
    required String bodyNo,
    required String email,
    required String password,
  });

  Future<DriverAccount> signIn({
    required String email,
    required String password,
  });

  /// Sends a password reset email. Completes normally even when the email has
  /// no account, so the app does not reveal which emails are registered.
  Future<void> sendPasswordReset(String email);

  Future<void> signOut();
}

/// In-memory accounts for tests and offline demos. Nothing is saved.
class MemoryAuthService implements AuthService {
  final Map<String, _MemoryUser> _users = {};
  DriverAccount? _current;

  @override
  Future<DriverAccount?> restoreSession() async => _current;

  @override
  Future<DriverAccount> signUp({
    required String name,
    required String bodyNo,
    required String email,
    required String password,
  }) async {
    final key = email.trim().toLowerCase();
    if (_users.containsKey(key)) {
      throw const AuthException('An account with this email already exists.');
    }
    if (password.length < 6) {
      throw const AuthException('Use a password of at least 6 characters.');
    }
    final account = DriverAccount(
      uid: 'uid-${_users.length + 1}',
      name: name,
      bodyNo: bodyNo,
      email: key,
    );
    _users[key] = _MemoryUser(password, account);
    _current = account;
    return account;
  }

  @override
  Future<DriverAccount> signIn({
    required String email,
    required String password,
  }) async {
    final user = _users[email.trim().toLowerCase()];
    if (user == null || user.password != password) {
      throw const AuthException('Wrong email or password.');
    }
    _current = user.account;
    return user.account;
  }

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> signOut() async => _current = null;
}

class _MemoryUser {
  _MemoryUser(this.password, this.account);

  final String password;
  final DriverAccount account;
}
