import '../models/auth_models.dart';

abstract interface class AuthRepository {
  List<WatadUser> get demoAccounts;
  WatadUser? authenticateCredentials(String usernameOrCode, String password);
  WatadUser? authenticatePin(String pin);
  bool verifyUnlock(WatadUser user, String pinOrPassword);
}

/// Realistic Egyptian supermarket RBAC mock repository for Phase 1E.
class MockAuthRepository implements AuthRepository {
  const MockAuthRepository();

  static const List<WatadUser> _accounts = [
    WatadUser(
      id: 'usr_admin',
      fullName: 'طارق إبراهيم',
      username: 'admin',
      employeeCode: 'EMP-001',
      role: WatadUserRole.admin,
      pinCode: '1111',
      branchName: 'الفرع الرئيسي',
      terminalCode: 'POS-01',
    ),
    WatadUser(
      id: 'usr_acc',
      fullName: 'هيثم جمال',
      username: 'acc',
      employeeCode: 'EMP-002',
      role: WatadUserRole.accountant,
      pinCode: '2222',
      branchName: 'الفرع الرئيسي',
      terminalCode: 'POS-01',
    ),
    WatadUser(
      id: 'usr_pos1',
      fullName: 'أحمد محمود',
      username: 'pos1',
      employeeCode: 'EMP-003',
      role: WatadUserRole.cashier,
      pinCode: '3333',
      branchName: 'الفرع الرئيسي',
      terminalCode: 'POS-01',
    ),
    WatadUser(
      id: 'usr_store',
      fullName: 'مصطفى عادل',
      username: 'store',
      employeeCode: 'EMP-004',
      role: WatadUserRole.storekeeper,
      pinCode: '4444',
      branchName: 'الفرع الرئيسي',
      terminalCode: 'POS-01',
    ),
  ];

  static const String _defaultPassword = '1234';

  @override
  List<WatadUser> get demoAccounts => _accounts;

  @override
  WatadUser? authenticateCredentials(String usernameOrCode, String password) {
    final normalized = usernameOrCode.trim().toLowerCase();
    if (normalized.isEmpty || password != _defaultPassword) return null;
    for (final user in _accounts) {
      if (user.username.toLowerCase() == normalized ||
          user.employeeCode.toLowerCase() == normalized) {
        return user;
      }
    }
    return null;
  }

  @override
  WatadUser? authenticatePin(String pin) {
    final normalized = pin.trim();
    if (normalized.length != 4) return null;
    for (final user in _accounts) {
      if (user.pinCode == normalized) {
        return user;
      }
    }
    return null;
  }

  @override
  bool verifyUnlock(WatadUser user, String pinOrPassword) {
    final trimmed = pinOrPassword.trim();
    if (trimmed.isEmpty) return false;
    return trimmed == user.pinCode || trimmed == _defaultPassword;
  }
}
