import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_repository.dart';
import '../domain/app_user.dart';

/// Repository provider (swap to FirebaseAuthRepository in Phase 2B).
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return PreviewAuthRepository();
});

/// Holds the active signed-in (or preview) [AppUser].
final authControllerProvider = NotifierProvider<AuthController, AppUser?>(
  AuthController.new,
);

class AuthController extends Notifier<AppUser?> {
  @override
  AppUser? build() => ref.read(authRepositoryProvider).currentUser;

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

  /// Quick preview switcher so the Owner can verify Customer vs Dealer UX.
  void enterPreviewRole(UserRole role) {
    state = AppUser(
      id: 'preview-${role.name}',
      name: role == UserRole.dealer ? 'JK Partner Studio' : 'Guest Customer',
      email: role == UserRole.dealer
          ? 'dealer@jktiles.example'
          : 'customer@jktiles.example',
      role: role,
      companyName: role == UserRole.dealer ? 'Apex Builders & Interiors' : null,
      isPreviewSession: true,
    );
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    state = null;
  }
}
