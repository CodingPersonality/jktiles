import 'package:flutter/foundation.dart';

/// Account roles supported by JK Trading Co. internal platform.
enum UserRole {
  salesman('Salesman', 'Browse catalog, estimate quotes & track live sales ledger'),
  team('Company Team', 'Internal office & management access with trade cost rates'),
  dealer('Dealer / Trade', 'Access trade pricing & submit bulk project inquiries'),
  customer('Customer', 'Browse catalog, estimate boxes & send inquiries');

  const UserRole(this.label, this.description);

  final String label;
  final String description;

  static UserRole fromString(String? raw) {
    return switch (raw) {
      'salesman' => UserRole.salesman,
      'team' => UserRole.team,
      'dealer' => UserRole.dealer,
      'customer' => UserRole.customer,
      _ => UserRole.salesman,
    };
  }
}

/// Authenticated (or preview-mode) team user profile for JK Trading Co.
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
    this.isActive = true,
    this.mustChangePassword = false,
    this.salesmanCode,
    this.territory,
    this.phone,
    this.createdByUid,
  });

  final String id;
  final String name;
  final String email;
  final UserRole role;
  final String? companyName;
  final bool isPreviewSession;
  final bool isAnonymous;
  final bool isAdmin;
  final bool isActive;
  final bool mustChangePassword;
  final String? salesmanCode;
  final String? territory;
  final String? phone;
  final String? createdByUid;

  bool get isDealer =>
      (role == UserRole.dealer || role == UserRole.team) && !isAnonymous;

  AppUser copyWith({
    String? id,
    String? name,
    String? email,
    UserRole? role,
    String? companyName,
    bool? isPreviewSession,
    bool? isAnonymous,
    bool? isAdmin,
    bool? isActive,
    bool? mustChangePassword,
    String? salesmanCode,
    String? territory,
    String? phone,
    String? createdByUid,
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
      isActive: isActive ?? this.isActive,
      mustChangePassword: mustChangePassword ?? this.mustChangePassword,
      salesmanCode: salesmanCode ?? this.salesmanCode,
      territory: territory ?? this.territory,
      phone: phone ?? this.phone,
      createdByUid: createdByUid ?? this.createdByUid,
    );
  }
}
