import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_handler.dart';
import '../domain/app_user.dart';
import 'auth_repository.dart';

/// Firebase Authentication + Firestore `users/{uid}` implementation strictly
/// locked down for Admin-provisioned JK Trading Co. salesmen & team accounts.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance;

  static const _provisionerAppName = 'adminProvisioner';

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  @override
  AppUser? get currentUser {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) return null;
    return AppUser(
      id: user.uid,
      name: user.displayName?.trim().isNotEmpty == true
          ? user.displayName!.trim()
          : (user.email ?? 'Team Member'),
      email: user.email ?? '',
      role: UserRole.salesman,
      isPreviewSession: false,
      isAnonymous: false,
      isActive: true,
    );
  }

  @override
  Future<AppUser?> loadCurrentUserProfile() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    // Anonymous guest sessions are never allowed in this internal app.
    if (user.isAnonymous) {
      await _auth.signOut();
      return null;
    }

    final isAdmin = await _checkIsAdmin(user.uid);

    try {
      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (doc.exists) {
        final profile = _fromFirestoreDoc(
          user,
          doc.data() ?? const {},
          isAdmin: isAdmin,
        );
        if (!profile.isActive && !isAdmin) {
          await _auth.signOut();
          return null;
        }
        return profile;
      }
    } catch (e, st) {
      ErrorHandler.logError(
        e,
        stackTrace: st,
        context: 'loadCurrentUserProfile',
      );
    }

    // Only Admin accounts without a `users/{uid}` record may proceed;
    // unprovisioned Firebase Auth accounts are rejected immediately.
    if (!isAdmin) {
      await _auth.signOut();
      return null;
    }

    return AppUser(
      id: user.uid,
      name: user.displayName?.trim().isNotEmpty == true
          ? user.displayName!.trim()
          : (user.email ?? 'Admin'),
      email: user.email ?? '',
      role: UserRole.team,
      companyName: 'JK Trading Co. · Admin',
      isPreviewSession: false,
      isAdmin: true,
      isActive: true,
    );
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final cleanEmail = email.trim().toLowerCase();
      final cred = await _auth.signInWithEmailAndPassword(
        email: cleanEmail,
        password: password,
      );
      final user = cred.user;
      if (user == null || user.isAnonymous) {
        await _auth.signOut();
        throw const AuthException('Sign-in failed. Please try again.');
      }

      final isAdmin = await _checkIsAdmin(user.uid);
      final doc = await _firestore.collection('users').doc(user.uid).get();

      if (!doc.exists) {
        if (!isAdmin) {
          await _auth.signOut();
          throw const AuthException(
            'Account not authorized. Ask JK Trading Co. Admin to create your access.',
          );
        }
        return AppUser(
          id: user.uid,
          name: user.displayName?.trim().isNotEmpty == true
              ? user.displayName!.trim()
              : cleanEmail.split('@').first,
          email: user.email ?? cleanEmail,
          role: UserRole.team,
          companyName: 'JK Trading Co. · Admin',
          isPreviewSession: false,
          isAdmin: true,
          isActive: true,
        );
      }

      final profile = _fromFirestoreDoc(
        user,
        doc.data() ?? const {},
        isAdmin: isAdmin,
      );

      if (!profile.isActive && !isAdmin) {
        await _auth.signOut();
        throw const AuthException(
          'Your account is currently deactivated. Contact JK Trading Co. Admin.',
        );
      }

      return profile;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e), cause: e);
    } catch (e) {
      if (e is AppException) rethrow;
      throw AuthException('Unable to sign in right now.', cause: e);
    }
  }

  static const String _resetActionUrl =
      'https://jktiles-app-2026.web.app/?action=recoveryDone';

  @override
  Future<void> sendPasswordReset(String email) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      throw const AuthException('Enter a valid team email address first.');
    }
    try {
      await _auth.sendPasswordResetEmail(
        email: cleanEmail,
        actionCodeSettings: ActionCodeSettings(
          url: _resetActionUrl,
          handleCodeInApp: false,
        ),
      );
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e), cause: e);
    }
  }

  @override
  Future<String> verifyPasswordResetCode(String linkOrCode) async {
    final code = PreviewAuthRepository.extractResetCode(linkOrCode);
    if (code.isEmpty) {
      throw const AuthException(
        'Paste the full reset link from your email or the reset code.',
      );
    }
    try {
      return await _auth.verifyPasswordResetCode(code);
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e), cause: e);
    }
  }

  @override
  Future<void> confirmPasswordReset({
    required String linkOrCode,
    required String newPassword,
  }) async {
    final code = PreviewAuthRepository.extractResetCode(linkOrCode);
    if (code.isEmpty) {
      throw const AuthException('Missing or invalid password reset code.');
    }
    final hasLetter = RegExp(r'[A-Za-z]').hasMatch(newPassword);
    final hasDigit = RegExp(r'[0-9]').hasMatch(newPassword);
    if (newPassword.length < 8 || !hasLetter || !hasDigit) {
      throw const AuthException(
        'Password must be at least 8 characters with both letters and numbers.',
      );
    }
    try {
      await _auth.confirmPasswordReset(code: code, newPassword: newPassword);
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e), cause: e);
    }
  }

  @override
  Future<void> changeOwnPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null || email.isEmpty) {
      throw const AuthException('Please sign in again before changing password.');
    }
    if (newPassword.length < 8) {
      throw const AuthException(
        'New password must be at least 8 characters long.',
      );
    }
    try {
      final credential = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);

      // Clear `mustChangePassword` flag if `users/{uid}` exists.
      final userRef = _firestore.collection('users').doc(user.uid);
      final snap = await userRef.get();
      if (snap.exists) {
        await userRef.update({
          'mustChangePassword': false,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e), cause: e);
    }
  }

  @override
  Stream<List<AppUser>> watchTeamAccounts() {
    return _firestore.collection('users').orderBy('name').snapshots().map((
      snap,
    ) {
      return snap.docs
          .map((doc) => _fromFirestoreMap(doc.id, doc.data()))
          .toList(growable: false);
    });
  }

  @override
  Future<AppUser> createTeamAccount({
    required String name,
    required String email,
    required String temporaryPassword,
    required UserRole role,
    String? companyName,
    String? salesmanCode,
    String? phone,
    String? territory,
    double monthlyTargetInr = 0,
    bool linkSalesmanLedger = true,
  }) async {
    final adminUser = _auth.currentUser;
    if (adminUser == null || adminUser.isAnonymous) {
      throw const AuthException('Admin sign-in is required.');
    }
    final isAdmin = await _checkIsAdmin(adminUser.uid);
    if (!isAdmin) {
      throw const AuthException(
        'Only company Admins can create salesman or team accounts.',
      );
    }

    final cleanName = name.trim();
    final cleanEmail = email.trim().toLowerCase();
    final cleanCompany = _cleanOptional(companyName) ?? 'JK Trading Co.';
    final cleanCode =
        _cleanOptional(salesmanCode)?.toUpperCase() ??
        'JK-SLM-${DateTime.now().millisecond.toString().padLeft(3, '0')}';
    final cleanPhone = _cleanOptional(phone) ?? '';
    final cleanTerritory = _cleanOptional(territory) ?? '';

    if (cleanName.isEmpty || cleanEmail.isEmpty || temporaryPassword.length < 8) {
      throw const AuthException(
        'Enter full name, valid email, and a temporary password of 8+ characters.',
      );
    }

    final secondaryAuth = await _getProvisionerAuth();
    String createdUid;
    try {
      final cred = await secondaryAuth.createUserWithEmailAndPassword(
        email: cleanEmail,
        password: temporaryPassword,
      );
      final newUser = cred.user;
      if (newUser == null) {
        throw const AuthException('Account creation did not return a user.');
      }
      await newUser.updateDisplayName(cleanName);
      createdUid = newUser.uid;
    } on FirebaseAuthException catch (e) {
      throw AuthException(_mapAuthError(e), cause: e);
    } finally {
      try {
        await secondaryAuth.signOut();
      } catch (_) {}
    }

    try {
      final userPayload = <String, dynamic>{
        'uid': createdUid,
        'name': cleanName,
        'email': cleanEmail,
        'role': role.name,
        'companyName': cleanCompany,
        'isActive': true,
        'mustChangePassword': true,
        'salesmanCode': role == UserRole.salesman ? cleanCode : null,
        'territory': cleanTerritory.isEmpty ? null : cleanTerritory,
        'phone': cleanPhone.isEmpty ? null : cleanPhone,
        'createdByUid': adminUser.uid,
        'createdAt': FieldValue.serverTimestamp(),
      };
      await _firestore.collection('users').doc(createdUid).set(userPayload);

      if (role == UserRole.salesman && linkSalesmanLedger) {
        await _firestore.collection('salesmen').doc(createdUid).set({
          'name': cleanName,
          'code': cleanCode,
          'roleType': 'salesman',
          'companyName': cleanCompany,
          'phone': cleanPhone,
          'territory': cleanTerritory,
          'email': cleanEmail,
          'monthlyTargetInr': monthlyTargetInr < 0 ? 0.0 : monthlyTargetInr,
          'isActive': true,
          'updatedAt': Timestamp.now(),
        });
      }

      return AppUser(
        id: createdUid,
        name: cleanName,
        email: cleanEmail,
        role: role,
        companyName: cleanCompany,
        salesmanCode: role == UserRole.salesman ? cleanCode : null,
        territory: cleanTerritory.isEmpty ? null : cleanTerritory,
        phone: cleanPhone.isEmpty ? null : cleanPhone,
        isPreviewSession: false,
        isActive: true,
        mustChangePassword: true,
        createdByUid: adminUser.uid,
      );
    } on FirebaseException catch (e) {
      throw AuthException(
        e.message ?? 'Auth user created but Firestore profile write failed.',
        cause: e,
      );
    }
  }

  @override
  Future<void> setTeamAccountActive({
    required String uid,
    required bool isActive,
  }) async {
    try {
      await _firestore.collection('users').doc(uid).update({
        'isActive': isActive,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final salesmanRef = _firestore.collection('salesmen').doc(uid);
      final salesmanSnap = await salesmanRef.get();
      if (salesmanSnap.exists) {
        await salesmanRef.update({
          'isActive': isActive,
          'updatedAt': Timestamp.now(),
        });
      }
    } on FirebaseException catch (e) {
      throw AuthException(
        e.message ?? 'Could not update account status.',
        cause: e,
      );
    }
  }

  Future<FirebaseAuth> _getProvisionerAuth() async {
    FirebaseApp app;
    try {
      app = Firebase.app(_provisionerAppName);
    } catch (_) {
      app = await Firebase.initializeApp(
        name: _provisionerAppName,
        options: Firebase.app().options,
      );
    }
    return FirebaseAuth.instanceFor(app: app);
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
    return _fromFirestoreMap(
      user.uid,
      data,
      fallbackName: user.displayName,
      fallbackEmail: user.email,
      isAdmin: isAdmin,
    );
  }

  AppUser _fromFirestoreMap(
    String uid,
    Map<String, dynamic> data, {
    String? fallbackName,
    String? fallbackEmail,
    bool isAdmin = false,
  }) {
    final role = UserRole.fromString(data['role'] as String?);
    final rawName = (data['name'] as String?)?.trim();
    return AppUser(
      id: uid,
      name: (rawName != null && rawName.isNotEmpty)
          ? rawName
          : (fallbackName ?? fallbackEmail ?? 'Team Member'),
      email: (data['email'] as String?) ?? fallbackEmail ?? '',
      role: role,
      companyName: data['companyName'] as String?,
      isPreviewSession: false,
      isAnonymous: false,
      isAdmin: isAdmin,
      isActive: data['isActive'] as bool? ?? true,
      mustChangePassword: data['mustChangePassword'] as bool? ?? false,
      salesmanCode: data['salesmanCode'] as String?,
      territory: data['territory'] as String?,
      phone: data['phone'] as String?,
      createdByUid: data['createdByUid'] as String?,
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
      'user-disabled' =>
        'This login has been disabled. Contact JK Trading Co. Admin.',
      'too-many-requests' =>
        'Too many sign-in attempts. Please wait a few minutes and try again.',
      'email-already-in-use' =>
        'An account already exists with this email address.',
      'weak-password' =>
        'Password is too weak (use at least 8 characters with letters and numbers).',
      'expired-action-code' =>
        'This password reset link has expired. Request a new one from Team Sign In.',
      'invalid-action-code' =>
        'This password reset link is invalid or has already been used.',
      'requires-recent-login' =>
        'Please re-enter your current password to continue.',
      'network-request-failed' =>
        'Network error. Please check your internet connection.',
      _ => e.message ?? 'Authentication failed (${e.code}).',
    };
  }
}
