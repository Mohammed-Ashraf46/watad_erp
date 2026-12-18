import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../audit/models/audit_models.dart';
import '../../audit/providers/audit_log_provider.dart';
import '../data/mock_auth_repository.dart';
import '../models/auth_models.dart';

/// Manages authentication, fast cashier PIN sign-in, session locking,
/// and offline simulation state.
class AuthController extends Notifier<AuthState> {
  final AuthRepository _repository = const MockAuthRepository();

  @override
  AuthState build() => const AuthState();

  List<WatadUser> get demoAccounts => _repository.demoAccounts;

  bool loginWithCredentials(
    String username,
    String password, {
    bool rememberUser = true,
  }) {
    final trimmedUser = username.trim();
    if (trimmedUser.isEmpty || password.isEmpty) {
      state = state.copyWith(
        errorMessage: 'يرجى إدخال اسم المستخدم وكلمة المرور.',
      );
      return false;
    }

    final user = _repository.authenticateCredentials(trimmedUser, password);
    if (user == null) {
      state = state.copyWith(
        errorMessage: 'اسم المستخدم أو كلمة المرور غير صحيحة.',
      );
      return false;
    }

    state = state.copyWith(
      status: AuthStatus.authenticated,
      currentUser: user,
      lastUsername: rememberUser ? user.username : '',
      clearError: true,
      isLoading: false,
      openPosZenOnLogin: false,
    );
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.security,
          action: AuditAction.login,
          severity: AuditSeverity.info,
          entityType: 'security_session',
          entityId: 'sec_${user.id}',
          entityCode: user.employeeCode,
          entityTitle: '${user.fullName} (${user.terminalCode})',
          summaryAr: 'تسجيل دخول إلى النظام عبر اسم المستخدم وكلمة المرور',
        );
    return true;
  }

  bool loginWithPin(
    String pin, {
    bool openPosZenDirectly = true,
  }) {
    final user = _repository.authenticatePin(pin);
    if (user == null) {
      state = state.copyWith(
        errorMessage: 'رمز الدخول السريع (PIN) غير صحيح.',
      );
      return false;
    }

    state = state.copyWith(
      status: AuthStatus.authenticated,
      currentUser: user,
      clearError: true,
      isLoading: false,
      openPosZenOnLogin: openPosZenDirectly,
    );
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.security,
          action: AuditAction.login,
          severity: AuditSeverity.info,
          entityType: 'security_session',
          entityId: 'sec_${user.id}',
          entityCode: user.employeeCode,
          entityTitle: '${user.fullName} (${user.terminalCode})',
          summaryAr: 'تسجيل دخول سريع عبر رمز PIN',
        );
    return true;
  }

  void lockSession() {
    if (state.status != AuthStatus.authenticated || state.currentUser == null) {
      return;
    }
    final user = state.currentUser!;
    state = state.copyWith(
      status: AuthStatus.locked,
      clearError: true,
      openPosZenOnLogin: false,
    );
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.security,
          action: AuditAction.sessionLocked,
          severity: AuditSeverity.info,
          entityType: 'security_session',
          entityId: 'sec_${user.id}',
          entityCode: user.employeeCode,
          entityTitle: '${user.fullName} (${user.terminalCode})',
          summaryAr: 'قفل شاشة الجلسة مؤقتاً',
        );
  }

  bool unlockSession(String pinOrPassword) {
    final user = state.currentUser;
    if (user == null) return false;

    if (!_repository.verifyUnlock(user, pinOrPassword)) {
      state = state.copyWith(
        errorMessage: 'رمز PIN أو كلمة المرور غير صحيحة لفتح الجلسة.',
      );
      return false;
    }

    state = state.copyWith(
      status: AuthStatus.authenticated,
      clearError: true,
    );
    ref.read(auditLogProvider.notifier).record(
          module: AuditModule.security,
          action: AuditAction.sessionUnlocked,
          severity: AuditSeverity.info,
          entityType: 'security_session',
          entityId: 'sec_${user.id}',
          entityCode: user.employeeCode,
          entityTitle: '${user.fullName} (${user.terminalCode})',
          summaryAr: 'إعادة فتح الجلسة بنجاح',
        );
    return true;
  }

  void logout() {
    final user = state.currentUser;
    state = AuthState(
      status: AuthStatus.unauthenticated,
      isOfflineMode: state.isOfflineMode,
      lastUsername: state.lastUsername,
    );
    if (user != null) {
      ref.read(auditLogProvider.notifier).record(
            module: AuditModule.security,
            action: AuditAction.logout,
            severity: AuditSeverity.info,
            entityType: 'security_session',
            entityId: 'sec_${user.id}',
            entityCode: user.employeeCode,
            entityTitle: '${user.fullName} (${user.terminalCode})',
            summaryAr: 'تسجيل خروج من النظام',
            overrideActorId: user.id,
            overrideActorName: user.fullName,
            overrideActorRoleAr: user.role.labelAr,
            overrideBranchName: user.branchName,
            overrideTerminalCode: user.terminalCode,
          );
    }
  }

  void toggleOfflineSimulation() {
    state = state.copyWith(isOfflineMode: !state.isOfflineMode);
  }

  void clearError() {
    if (state.errorMessage == null) return;
    state = state.copyWith(clearError: true);
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);
