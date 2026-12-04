import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'auth_service.dart';

/// Real accounts: Firebase Authentication (email + password) plus a small
/// profile document at users/{uid} with the driver's name and body number.
class FirebaseAuthService implements AuthService {
  FirebaseAuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
      : _auth = auth ?? FirebaseAuth.instance,
        _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  static const _profileTimeout = Duration(seconds: 8);

  @override
  Future<DriverAccount?> restoreSession() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    return _accountFor(user);
  }

  @override
  Future<DriverAccount> signUp({
    required String name,
    required String bodyNo,
    required String email,
    required String password,
  }) async {
    final User user;
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final created = credential.user;
      if (created == null) {
        throw const AuthException('Could not create the account. Try again.');
      }
      user = created;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_messageFor(e.code));
    }

    try {
      await user.updateDisplayName(name);
      await _db.collection('users').doc(user.uid).set({
        'name': name,
        'bodyNo': bodyNo,
        'createdAt': FieldValue.serverTimestamp(),
      }).timeout(_profileTimeout);
    } on Object {
      // The account exists but the profile could not be saved (usually no
      // internet). The driver can still log in; the name is kept in the
      // account itself, the body number is asked for again later.
      throw const AuthException(
        'Your account was created, but your profile could not be saved. '
        'Check your internet connection and log in.',
      );
    }
    return DriverAccount(
      uid: user.uid,
      name: name,
      bodyNo: bodyNo,
      email: user.email ?? email.trim(),
    );
  }

  @override
  Future<DriverAccount> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthException('Could not log in. Try again.');
      }
      return _accountFor(user);
    } on FirebaseAuthException catch (e) {
      throw AuthException(_messageFor(e.code));
    }
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      // Do not reveal whether the email has an account.
      if (e.code == 'user-not-found') return;
      throw AuthException(_messageFor(e.code));
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  Future<DriverAccount> _accountFor(User user) async {
    var name = user.displayName ?? '';
    var bodyNo = '--';
    try {
      final snapshot = await _db
          .collection('users')
          .doc(user.uid)
          .get()
          .timeout(_profileTimeout);
      final data = snapshot.data();
      if (data != null) {
        name = (data['name'] as String?) ?? name;
        bodyNo = (data['bodyNo'] as String?) ?? bodyNo;
      }
    } on Object {
      // Offline or slow: fall back to what the account itself knows.
    }
    if (name.isEmpty) name = user.email ?? 'Driver';
    return DriverAccount(
      uid: user.uid,
      name: name,
      bodyNo: bodyNo,
      email: user.email ?? '',
    );
  }

  static String _messageFor(String code) {
    switch (code) {
      case 'invalid-email':
        return 'That email address does not look right.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Wrong email or password.';
      case 'email-already-in-use':
        return 'An account with this email already exists. Try logging in.';
      case 'weak-password':
        return 'Use a password of at least 6 characters.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Wait a few minutes and try again.';
      case 'network-request-failed':
        return 'No internet connection. Check your connection and try again.';
      default:
        return 'Something went wrong ($code). Try again.';
    }
  }
}
