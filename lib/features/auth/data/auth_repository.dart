import '../domain/app_user.dart';

/// Contract for user authentication (local preview now, Firebase Auth in Phase 2B).
abstract interface class AuthRepository {
  AppUser? get currentUser;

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

  Future<void> signOut();
}

/// Local preview implementation used until Firebase Auth is linked.
class PreviewAuthRepository implements AuthRepository {
  AppUser? _currentUser;

  @override
  AppUser? get currentUser => _currentUser;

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
  Future<void> signOut() async {
    _currentUser = null;
  }
}
