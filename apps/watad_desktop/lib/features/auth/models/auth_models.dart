import 'package:flutter/material.dart';
import 'package:watad_core/watad_core.dart';

enum WatadUserRole {
  admin('مدير النظام', 'Admin'),
  accountant('محاسب', 'Accountant'),
  cashier('كاشير', 'Cashier'),
  storekeeper('أمين مخزن', 'Storekeeper');

  const WatadUserRole(this.labelAr, this.labelEn);
  final String labelAr;
  final String labelEn;

  WatadSemanticPalette palette(WatadColors colors) {
    return switch (this) {
      WatadUserRole.admin => colors.indigo,
      WatadUserRole.accountant => colors.teal,
      WatadUserRole.cashier => colors.emerald,
      WatadUserRole.storekeeper => colors.amber,
    };
  }
}

@immutable
class WatadUser {
  const WatadUser({
    required this.id,
    required this.fullName,
    required this.username,
    required this.employeeCode,
    required this.role,
    required this.pinCode,
    required this.branchName,
    required this.terminalCode,
  });

  final String id;
  final String fullName;
  final String username;
  final String employeeCode;
  final WatadUserRole role;
  final String pinCode;
  final String branchName;
  final String terminalCode;

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return 'و';
    if (parts.length == 1) return parts[0].substring(0, 1);
    return '${parts[0].substring(0, 1)}${parts[1].substring(0, 1)}';
  }
}

enum AuthStatus {
  unauthenticated,
  authenticated,
  locked,
}

@immutable
class AuthState {
  const AuthState({
    this.status = AuthStatus.unauthenticated,
    this.currentUser,
    this.isOfflineMode = false,
    this.lastUsername = '',
    this.errorMessage,
    this.isLoading = false,
    this.openPosZenOnLogin = false,
  });

  final AuthStatus status;
  final WatadUser? currentUser;
  final bool isOfflineMode;
  final String lastUsername;
  final String? errorMessage;
  final bool isLoading;
  final bool openPosZenOnLogin;

  AuthState copyWith({
    AuthStatus? status,
    WatadUser? currentUser,
    bool clearUser = false,
    bool? isOfflineMode,
    String? lastUsername,
    String? errorMessage,
    bool clearError = false,
    bool? isLoading,
    bool? openPosZenOnLogin,
  }) {
    return AuthState(
      status: status ?? this.status,
      currentUser: clearUser ? null : (currentUser ?? this.currentUser),
      isOfflineMode: isOfflineMode ?? this.isOfflineMode,
      lastUsername: lastUsername ?? this.lastUsername,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isLoading: isLoading ?? this.isLoading,
      openPosZenOnLogin: openPosZenOnLogin ?? this.openPosZenOnLogin,
    );
  }
}
