import '../domain/app_user.dart';

/// Contract for user authentication (Firebase Auth in live app, preview in tests).
abstract interface class AuthRepository {
  AppUser? get currentUser;

  Future<AppUser?> loadCurrentUserProfile();

  Future<AppUser> signIn({
    required String email,
    required String password,
    required UserRole role,
    String? companyName,
  });

  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? companyName,
  });

  Future<AppUser> signInAsGuest();

  Future<void> signOut();
}

/// Local preview implementation used in offline widget tests.
class PreviewAuthRepository implements AuthRepository {
  AppUser? _currentUser;

  @override
  AppUser? get currentUser => _currentUser;

  @override
  Future<AppUser?> loadCurrentUserProfile() async => _currentUser;

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
    required UserRole role,
    String? companyName,
  }) async {
    final trimmedEmail = email.trim();
    final derivedName = trimmedEmail.contains('@')
        ? trimmedEmail.split('@').first
        : trimmedEmail;
    _currentUser = AppUser(
      id: 'preview-${role.name}',
      name: derivedName.isEmpty ? role.label : derivedName,
      email: trimmedEmail,
      role: role,
      companyName: role == UserRole.dealer ? companyName?.trim() : null,
      isPreviewSession: true,
    );
    return _currentUser!;
  }

  @override
  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
    String? companyName,
  }) async {
    _currentUser = AppUser(
      id: 'preview-${role.name}',
      name: name.trim(),
      email: email.trim(),
      role: role,
      companyName: role == UserRole.dealer ? companyName?.trim() : null,
      isPreviewSession: true,
    );
    return _currentUser!;
  }

  @override
  Future<AppUser> signInAsGuest() async {
    _currentUser = const AppUser(
      id: 'preview-guest',
      name: 'Guest Customer',
      email: '',
      role: UserRole.customer,
      isPreviewSession: true,
      isAnonymous: true,
    );
    return _currentUser!;
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
  }
}
