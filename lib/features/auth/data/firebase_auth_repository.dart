import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_handler.dart';
import '../domain/app_user.dart';
import 'auth_repository.dart';

/// Firebase Authentication + Firestore `users/{uid}` implementation.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  @override
  AppUser? get currentUser {
    final user = _auth.currentUser;
    if (user == null) return null;
    return AppUser(
      id: user.uid,
      name: user.displayName ?? (user.isAnonymous ? 'Guest Customer' : 'User'),
      email: user.email ?? '',
      role: UserRole.customer,
      isPreviewSession: false,
      isAnonymous: user.isAnonymous,
    );
  }

  @override
  Future<AppUser?> loadCurrentUserProfile() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    if (user.isAnonymous) {
      return AppUser(
        id: user.uid,
        name: 'Guest Customer',
        email: '',
        role: UserRole.customer,
        isPreviewSession: false,
        isAnonymous: true,
      );
    }

    var isAdmin = false;
    try {
      final adminDoc = await _firestore.collection('admins').doc(user.uid).get();
      isAdmin = adminDoc.exists;
    } catch (e, st) {
      ErrorHandler.logError(e, stackTrace: st, context: 'checkAdminStatus');
    }

    try {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (doc.exists) {
        return _fromFirestoreDoc(user, doc.data() ?? const {}, isAdmin: isAdmin);
      }
    } catch (e, st) {
      ErrorHandler.logError(e, stackTrace: st, context: 'loadCurrentUserProfile');
    }

    return AppUser(
      id: user.uid,
      name: user.displayName ?? (user.email ?? 'User'),
      email: user.email ?? '',
      role: UserRole.customer,
      isPreviewSession: false,
      isAdmin: isAdmin,
    );
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
    required UserRole role,
    String? companyName,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user;
      if (user == null) {
        throw const AuthException('Sign-in failed. Please try again.');
      }

      final isAdmin = await _checkIsAdmin(user.uid);
      final docRef = _firestore.collection('users').doc(user.uid);
      final doc = await docRef.get();
      if (doc.exists) {
        return _fromFirestoreDoc(user, doc.data() ?? const {}, isAdmin: isAdmin);
      }

      // First-time profile creation if Auth user existed without Firestore doc.
      final displayName = user.displayName?.trim().isNotEmpty == true
          ? user.displayName!.trim()
          : email.trim().split('@').first;
      await docRef.set({
        'uid': user.uid,
        'name': displayName,
        'email': user.email ?? email.trim(),
        'role': role.name,
        'companyName':
            role == UserRole.dealer ? _cleanOptional(companyName) : null,
        'createdAt': FieldValue.serverTimestamp(),
      });

      return AppUser(
        id: user.uid,
        name: displayName,
        email: user.email ?? email.trim(),
        role: role,
        companyName:
            role == UserRole.dealer ? _cleanOptional(companyName) : null,
        isPreviewSession: false,
        isAdmin: isAdmin,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e), cause: e);
    } catch (e) {
      if (e is AppException) rethrow;
      throw AuthException('Unable to sign in right now.', cause: e);
    }
  }

  @override
  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? companyName,
  }) async {
    try {
      final cleanName = name.trim();
      final cleanEmail = email.trim();
      final cred = await _auth.createUserWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
      final user = cred.user;
      if (user == null) {
        throw const AuthException('Registration failed. Please try again.');
      }

      await user.updateDisplayName(cleanName);
      final cleanCompany =
          role == UserRole.dealer ? _cleanOptional(companyName) : null;

      await _firestore.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'name': cleanName,
        'email': cleanEmail,
        'role': role.name,
        'companyName': cleanCompany,
        'createdAt': FieldValue.serverTimestamp(),
      });

      return AppUser(
        id: user.uid,
        name: cleanName,
        email: cleanEmail,
        role: role,
        companyName: cleanCompany,
        isPreviewSession: false,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e), cause: e);
    } catch (e) {
      if (e is AppException) rethrow;
      throw AuthException('Unable to create account right now.', cause: e);
    }
  }

  @override
  Future<AppUser> signInAsGuest() async {
    try {
      final cred = await _auth.signInAnonymously();
      final user = cred.user;
      if (user == null) {
        throw const AuthException('Guest sign-in failed.');
      }
      return AppUser(
        id: user.uid,
        name: 'Guest Customer',
        email: '',
        role: UserRole.customer,
        isPreviewSession: false,
        isAnonymous: true,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e), cause: e);
    }
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<bool> _checkIsAdmin(String uid) async {
    try {
      final doc = await _firestore.collection('admins').doc(uid).get();
      return doc.exists;
    } catch (e, st) {
      ErrorHandler.logError(e, stackTrace: st, context: 'checkIsAdmin');
      return false;
    }
  }

  AppUser _fromFirestoreDoc(
    User user,
    Map<String, dynamic> data, {
    bool isAdmin = false,
  }) {
    final roleStr = data['role'] as String?;
    final role = roleStr == UserRole.dealer.name
        ? UserRole.dealer
        : UserRole.customer;
    return AppUser(
      id: user.uid,
      name: (data['name'] as String?)?.trim().isNotEmpty == true
          ? data['name'] as String
          : (user.displayName ?? user.email ?? 'User'),
      email: (data['email'] as String?) ?? user.email ?? '',
      role: role,
      companyName: data['companyName'] as String?,
      isPreviewSession: false,
      isAnonymous: user.isAnonymous,
      isAdmin: isAdmin,
    );
  }

  String? _cleanOptional(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  String _mapAuthError(FirebaseAuthException e) {
    return switch (e.code) {
      'invalid-email' => 'Please enter a valid email address.',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' =>
        'Incorrect email or password.',
      'email-already-in-use' =>
        'An account already exists with this email.',
      'weak-password' => 'Password is too weak (use at least 6 characters).',
      'network-request-failed' =>
        'Network error. Please check your internet connection.',
      _ => e.message ?? 'Authentication failed (${e.code}).',
    };
  }
}
