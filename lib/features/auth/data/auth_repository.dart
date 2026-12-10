import 'dart:async';

import '../domain/app_user.dart';

/// Contract for company authentication & Admin-only account provisioning.
abstract interface class AuthRepository {
  AppUser? get currentUser;

  Future<AppUser?> loadCurrentUserProfile();

  Future<AppUser> signIn({
    required String email,
    required String password,
  });

  Future<void> sendPasswordReset(String email);

  Future<String> verifyPasswordResetCode(String linkOrCode);

  Future<void> confirmPasswordReset({
    required String linkOrCode,
    required String newPassword,
  });

  Future<void> changeOwnPassword({
    required String currentPassword,
    required String newPassword,
  });

  /// Admin-only stream of provisioned company team & salesman accounts.
  Stream<List<AppUser>> watchTeamAccounts();

  /// Admin-only provisioning of a new salesman or company team login.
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
  });

  /// Admin-only activation / deactivation of an existing account.
  Future<void> setTeamAccountActive({
    required String uid,
    required bool isActive,
  });

  Future<void> signOut();
}

/// In-memory auth repository used when Firebase Auth is unavailable (e.g. unit tests).
class PreviewAuthRepository implements AuthRepository {
  PreviewAuthRepository({
    AppUser? initialUser,
    List<AppUser>? initialTeamAccounts,
  }) : _currentUser = initialUser,
       _teamAccounts = List<AppUser>.from(initialTeamAccounts ?? const []);

  AppUser? _currentUser;
  final List<AppUser> _teamAccounts;
  final _teamController = StreamController<List<AppUser>>.broadcast();

  void _emitTeam() {
    if (!_teamController.isClosed) {
      _teamController.add(List<AppUser>.unmodifiable(_teamAccounts));
    }
  }

  @override
  AppUser? get currentUser => _currentUser;

  @override
  Future<AppUser?> loadCurrentUserProfile() async => _currentUser;

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final trimmedEmail = email.trim().toLowerCase();
    final matched = _teamAccounts.cast<AppUser?>().firstWhere(
      (u) => u?.email.toLowerCase() == trimmedEmail,
      orElse: () => null,
    );
    if (matched != null) {
      if (!matched.isActive) {
        throw StateError('Account deactivated');
      }
      _currentUser = matched;
      return matched;
    }

    final derivedName = trimmedEmail.contains('@')
        ? trimmedEmail.split('@').first
        : trimmedEmail;
    _currentUser = AppUser(
      id: 'preview-salesman',
      name: derivedName.isEmpty ? 'Salesman' : derivedName,
      email: trimmedEmail,
      role: UserRole.salesman,
      companyName: 'JK Trading Co.',
      isPreviewSession: true,
      isActive: true,
    );
    return _currentUser!;
  }

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<String> verifyPasswordResetCode(String linkOrCode) async {
    final code = extractResetCode(linkOrCode);
    if (code.isEmpty) {
      throw StateError('Invalid or missing reset code.');
    }
    return _teamAccounts.isNotEmpty
        ? _teamAccounts.first.email
        : 'team@jktiles.co';
  }

  @override
  Future<void> confirmPasswordReset({
    required String linkOrCode,
    required String newPassword,
  }) async {
    final code = extractResetCode(linkOrCode);
    if (code.isEmpty || newPassword.length < 8) {
      throw StateError('Invalid code or weak password.');
    }
  }

  /// Extracts a Firebase `oobCode` from either a raw code or full URL.
  static String extractResetCode(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) return '';
    if (!trimmed.startsWith('http') &&
        !trimmed.contains('?') &&
        !trimmed.contains('&')) {
      return trimmed;
    }
    final normalized = trimmed.replaceAll('&amp;', '&');
    final uri = Uri.tryParse(normalized);
    if (uri != null) {
      for (final key in ['oobCode', 'oobcode']) {
        final direct = uri.queryParameters[key]?.trim();
        if (direct != null && direct.isNotEmpty) return direct;
      }
      for (final wrapper in ['url', 'link', 'q', 'redirect', 'continueUrl']) {
        final nestedRaw = uri.queryParameters[wrapper];
        if (nestedRaw != null && nestedRaw.contains('oobCode')) {
          final nested = Uri.tryParse(nestedRaw.replaceAll('&amp;', '&'));
          final code = nested?.queryParameters['oobCode']?.trim();
          if (code != null && code.isNotEmpty) return code;
        }
      }
    }
    final match = RegExp(r'oobCode=([^&#]+)', caseSensitive: false)
        .firstMatch(normalized);
    return match != null ? Uri.decodeComponent(match.group(1)!) : '';
  }

  @override
  Future<void> changeOwnPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (_currentUser != null) {
      _currentUser = _currentUser!.copyWith(mustChangePassword: false);
    }
  }

  @override
  Stream<List<AppUser>> watchTeamAccounts() async* {
    yield List<AppUser>.unmodifiable(_teamAccounts);
    yield* _teamController.stream;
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
    final created = AppUser(
      id: 'preview-${DateTime.now().microsecondsSinceEpoch}',
      name: name.trim(),
      email: email.trim().toLowerCase(),
      role: role,
      companyName: companyName?.trim(),
      salesmanCode: salesmanCode?.trim(),
      phone: phone?.trim(),
      territory: territory?.trim(),
      isPreviewSession: true,
      isActive: true,
      mustChangePassword: true,
      createdByUid: _currentUser?.id ?? 'preview-admin',
    );
    _teamAccounts.add(created);
    _emitTeam();
    return created;
  }

  @override
  Future<void> setTeamAccountActive({
    required String uid,
    required bool isActive,
  }) async {
    final idx = _teamAccounts.indexWhere((u) => u.id == uid);
    if (idx >= 0) {
      _teamAccounts[idx] = _teamAccounts[idx].copyWith(isActive: isActive);
      _emitTeam();
    }
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
  }
}
