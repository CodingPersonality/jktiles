import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_repository.dart';
import '../data/firebase_auth_repository.dart';
import '../domain/app_user.dart';

/// Indicates whether Firebase is initialized in the active runtime.
bool get isFirebaseAvailable => Firebase.apps.isNotEmpty;

/// Repository provider using Firebase Auth when initialized, else preview mode.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (isFirebaseAvailable) {
    return FirebaseAuthRepository();
  }
  return PreviewAuthRepository();
});

/// Holds the active signed-in (or preview) [AppUser].
final authControllerProvider = NotifierProvider<AuthController, AppUser?>(
  AuthController.new,
);

class AuthController extends Notifier<AppUser?> {
  @override
  AppUser? build() {
    final repo = ref.read(authRepositoryProvider);
    final initial = repo.currentUser;
    if (initial != null && isFirebaseAvailable) {
      unawaited(_hydrateProfile(repo));
    }
    return initial;
  }

  Future<void> _hydrateProfile(AuthRepository repo) async {
    final profile = await repo.loadCurrentUserProfile();
    if (profile != null) {
      state = profile;
    }
  }

  Future<void> signIn({
    required String email,
    required String password,
    required UserRole role,
    String? companyName,
  }) async {
    state = await ref.read(authRepositoryProvider).signIn(
          email: email,
          password: password,
          role: role,
          companyName: companyName,
        );
  }

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? companyName,
  }) async {
    state = await ref.read(authRepositoryProvider).register(
          name: name,
          email: email,
          password: password,
          role: role,
          companyName: companyName,
        );
  }

  Future<void> signInAsGuest() async {
    state = await ref.read(authRepositoryProvider).signInAsGuest();
  }

  /// Quick preview switcher used in offline tests / unconfigured preview mode.
  void enterPreviewRole(UserRole role, {bool isAdmin = false}) {
    state = AppUser(
      id: 'preview-${role.name}',
      name: isAdmin
          ? 'JKtiles Admin'
          : (role == UserRole.dealer ? 'JK Partner Studio' : 'Guest Customer'),
      email: isAdmin
          ? 'admin@jktiles.example'
          : (role == UserRole.dealer
              ? 'dealer@jktiles.example'
              : 'customer@jktiles.example'),
      role: role,
      companyName: role == UserRole.dealer ? 'Apex Builders & Interiors' : null,
      isPreviewSession: true,
      isAdmin: isAdmin,
    );
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    state = null;
  }
}
