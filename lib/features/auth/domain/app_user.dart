import 'package:flutter/foundation.dart';

/// Account roles supported by JKtiles.
enum UserRole {
  customer('Customer', 'Browse catalog, estimate boxes & send inquiries'),
  dealer('Dealer / Builder', 'Access trade pricing & submit bulk project inquiries');

  const UserRole(this.label, this.description);

  final String label;
  final String description;
}

/// Authenticated (or preview-mode) user profile for JKtiles.
@immutable
class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.companyName,
    this.isPreviewSession = false,
    this.isAnonymous = false,
    this.isAdmin = false,
  });

  final String id;
  final String name;
  final String email;
  final UserRole role;
  final String? companyName;
  final bool isPreviewSession;
  final bool isAnonymous;
  final bool isAdmin;

  bool get isDealer => role == UserRole.dealer && !isAnonymous;

  AppUser copyWith({
    String? id,
    String? name,
    String? email,
    UserRole? role,
    String? companyName,
    bool? isPreviewSession,
    bool? isAnonymous,
    bool? isAdmin,
  }) {
    return AppUser(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      companyName: companyName ?? this.companyName,
      isPreviewSession: isPreviewSession ?? this.isPreviewSession,
      isAnonymous: isAnonymous ?? this.isAnonymous,
      isAdmin: isAdmin ?? this.isAdmin,
    );
  }
}
