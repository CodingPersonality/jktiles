import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_repository.dart';
import '../data/firebase_auth_repository.dart';
import '../domain/app_user.dart';

/// Indicates whether Firebase is initialized in the active runtime.
bool get isFirebaseAvailable => Firebase.apps.isNotEmpty;

/// Controls whether unauthenticated visitors are redirected to `/login`.
/// Enabled automatically in live Firebase builds; overridable in tests.
final authGateEnabledProvider = Provider<bool>((ref) => isFirebaseAvailable);

/// Repository provider using Firebase Auth when initialized, else preview mode.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  if (isFirebaseAvailable) {
    return FirebaseAuthRepository();
  }
  return PreviewAuthRepository();
});

/// Admin-only live stream of provisioned team & salesman accounts.
final teamAccountsProvider = StreamProvider<List<AppUser>>((ref) {
  return ref.watch(authRepositoryProvider).watchTeamAccounts();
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
    state = profile;
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    state = await ref.read(authRepositoryProvider).signIn(
      email: email,
      password: password,
    );
  }

  Future<void> sendPasswordReset(String email) {
    return ref.read(authRepositoryProvider).sendPasswordReset(email);
  }

  Future<String> verifyPasswordResetCode(String linkOrCode) {
    return ref.read(authRepositoryProvider).verifyPasswordResetCode(linkOrCode);
  }

  Future<void> confirmPasswordReset({
    required String linkOrCode,
    required String newPassword,
  }) {
    return ref.read(authRepositoryProvider).confirmPasswordReset(
      linkOrCode: linkOrCode,
      newPassword: newPassword,
    );
  }

  Future<void> changeOwnPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await ref.read(authRepositoryProvider).changeOwnPassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    if (state != null) {
      state = state!.copyWith(mustChangePassword: false);
    }
  }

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
  }) {
    return ref.read(authRepositoryProvider).createTeamAccount(
      name: name,
      email: email,
      temporaryPassword: temporaryPassword,
      role: role,
      companyName: companyName,
      salesmanCode: salesmanCode,
      phone: phone,
      territory: territory,
      monthlyTargetInr: monthlyTargetInr,
      linkSalesmanLedger: linkSalesmanLedger,
    );
  }

  Future<void> setTeamAccountActive({
    required String uid,
    required bool isActive,
  }) {
    return ref.read(authRepositoryProvider).setTeamAccountActive(
      uid: uid,
      isActive: isActive,
    );
  }

  /// Quick preview switcher used in offline tests / unconfigured preview mode.
  void enterPreviewRole(UserRole role, {bool isAdmin = false}) {
    state = AppUser(
      id: 'preview-${role.name}',
      name: isAdmin
          ? 'JK Tiles Co. Admin'
          : (role == UserRole.dealer
                ? 'JK Partner Studio'
                : (role == UserRole.team
                      ? 'Suresh Iyer'
                      : 'Arjun Rao')),
      email: isAdmin
          ? 'admin@jktiles.example'
          : (role == UserRole.dealer
                ? 'dealer@jktiles.example'
                : (role == UserRole.team
                      ? 'team@jktiles.example'
                      : 'arjun.rao@jktiles.example')),
      role: role,
      companyName: (role == UserRole.dealer || role == UserRole.team)
          ? 'JK Tiles Co. · Team'
          : 'JK Tiles Co. · Salesman',
      isPreviewSession: true,
      isAdmin: isAdmin,
      isActive: true,
    );
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    state = null;
  }
}
