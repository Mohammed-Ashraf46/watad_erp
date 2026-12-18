import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../models/auth_models.dart';
import '../state/auth_controller.dart';
import '../widgets/login_brand_panel.dart';
import '../widgets/pin_pad_widget.dart';

enum _LoginMode {
  credentials('بيانات الموظف'),
  pinQuick('دخول سريع للكاشير');

  const _LoginMode(this.labelAr);
  final String labelAr;
}

/// Enterprise split-screen login view supporting standard credentials and
/// fast 4-digit cashier PIN / barcode sign-in.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _usernameFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();

  _LoginMode _mode = _LoginMode.credentials;
  bool _obscurePassword = true;
  bool _rememberUser = true;
  bool _openPosZenDirectly = true;
  bool _showDemoHelper = false;

  @override
  void initState() {
    super.initState();
    final lastUser = ref.read(authControllerProvider).lastUsername;
    if (lastUser.isNotEmpty) {
      _usernameController.text = lastUser;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _mode == _LoginMode.credentials) {
        _usernameFocus.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _usernameFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _submitCredentials() {
    ref.read(authControllerProvider.notifier).loginWithCredentials(
          _usernameController.text,
          _passwordController.text,
          rememberUser: _rememberUser,
        );
  }

  void _submitPin(String pin) {
    ref.read(authControllerProvider.notifier).loginWithPin(
          pin,
          openPosZenDirectly: _openPosZenDirectly,
        );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final auth = ref.watch(authControllerProvider);
    final authNotifier = ref.read(authControllerProvider.notifier);
    final themeSettings = ref.watch(themeControllerProvider);
    final themeNotifier = ref.read(themeControllerProvider.notifier);

    return Scaffold(
      backgroundColor: colors.canvas,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 900;

          final authWorkspace = Stack(
            children: [
              // Top-end theme toggle
              Positioned(
                top: 16,
                left: 16,
                child: Tooltip(
                  message: 'تبديل المظهر (${themeSettings.mode.labelAr})',
                  child: InkWell(
                    onTap: themeNotifier.cycleThemeMode,
                    borderRadius: BorderRadius.circular(spacing.borderRadius),
                    child: Container(
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border.all(color: colors.border, width: 1),
                        borderRadius:
                            BorderRadius.circular(spacing.borderRadius),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            switch (themeSettings.mode) {
                              WatadThemeMode.enterpriseDark =>
                                Icons.dark_mode_outlined,
                              WatadThemeMode.enterpriseLight =>
                                Icons.light_mode_outlined,
                              WatadThemeMode.highContrastPos =>
                                Icons.contrast_outlined,
                            },
                            size: 15,
                            color: colors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            themeSettings.mode.labelAr,
                            style: textTheme.labelSmall?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 48,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!isWide) ...[
                          _CompactMobileHeader(colors: colors),
                          const SizedBox(height: 16),
                        ],
                        Container(
                          padding: EdgeInsets.all(spacing.xl),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            border: Border.all(
                              color: colors.borderStrong,
                              width: 1,
                            ),
                            borderRadius: BorderRadius.circular(
                              spacing.borderRadius + 2,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'تسجيل الدخول',
                                style: textTheme.titleLarge,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'أدخل بياناتك أو استخدم رمز الدخول السريع',
                                style: textTheme.bodySmall,
                              ),
                              SizedBox(height: spacing.md),
                              // Mode Switcher
                              Container(
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  color: colors.panel,
                                  border: Border.all(
                                    color: colors.border,
                                    width: 1,
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    spacing.borderRadius,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    for (final m in _LoginMode.values)
                                      Expanded(
                                        child: InkWell(
                                          onTap: () {
                                            authNotifier.clearError();
                                            setState(() => _mode = m);
                                          },
                                          borderRadius: BorderRadius.circular(
                                            spacing.borderRadius - 1,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 7,
                                            ),
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: _mode == m
                                                  ? colors.accent
                                                  : Colors.transparent,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                spacing.borderRadius - 1,
                                              ),
                                            ),
                                            child: Text(
                                              m.labelAr,
                                              style: textTheme.labelSmall
                                                  ?.copyWith(
                                                color: _mode == m
                                                    ? colors.onAccent
                                                    : colors.textSecondary,
                                                fontWeight: _mode == m
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              SizedBox(height: spacing.lg),
                              if (_mode == _LoginMode.credentials) ...[
                                WatadTextField(
                                  controller: _usernameController,
                                  focusNode: _usernameFocus,
                                  label: 'اسم المستخدم أو كود الموظف',
                                  hintText: 'مثال: admin أو EMP-001',
                                  prefixIcon:
                                      const Icon(Icons.person_outline, size: 17),
                                  onChanged: (_) => authNotifier.clearError(),
                                  onSubmitted: (_) =>
                                      _passwordFocus.requestFocus(),
                                ),
                                const SizedBox(height: 16),
                                WatadTextField(
                                  controller: _passwordController,
                                  focusNode: _passwordFocus,
                                  label: 'كلمة المرور',
                                  hintText: '••••',
                                  obscureText: _obscurePassword,
                                  prefixIcon: const Icon(
                                    Icons.lock_outline,
                                    size: 17,
                                  ),
                                  suffixIcon: IconButton(
                                    onPressed: () => setState(
                                      () => _obscurePassword =
                                          !_obscurePassword,
                                    ),
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      size: 17,
                                    ),
                                  ),
                                  onChanged: (_) => authNotifier.clearError(),
                                  onSubmitted: (_) => _submitCredentials(),
                                ),
                                const SizedBox(height: 16),
                                WatadToggleRow(
                                  label: 'تذكر اسم المستخدم على هذا الجهاز',
                                  value: _rememberUser,
                                  onChanged: (v) =>
                                      setState(() => _rememberUser = v),
                                ),
                                const SizedBox(height: 18),
                                SizedBox(
                                  height: 40,
                                  child: FilledButton(
                                    onPressed: _submitCredentials,
                                    child: const Text('دخول للنظام'),
                                  ),
                                ),
                              ] else ...[
                                PinCodeEntry(
                                  onChanged: authNotifier.clearError,
                                  onSubmitPin: _submitPin,
                                ),
                                const SizedBox(height: 16),
                                WatadToggleRow(
                                  label: 'فتح شاشة الكاشير مباشرة (POS Zen Mode)',
                                  value: _openPosZenDirectly,
                                  onChanged: (v) =>
                                      setState(() => _openPosZenDirectly = v),
                                ),
                              ],
                              if (auth.errorMessage != null) ...[
                                SizedBox(height: spacing.md),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.rose.tintBg,
                                    border: Border.all(
                                      color: colors.rose.tintBorder,
                                      width: 1,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      spacing.borderRadius,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.error_outline,
                                        size: 16,
                                        color: colors.rose.primary,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          auth.errorMessage!,
                                          style: textTheme.labelSmall?.copyWith(
                                            color: colors.rose.primary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Quick Demo Accounts Helper
                        _DemoAccountsHelper(
                          isExpanded: _showDemoHelper,
                          accounts: authNotifier.demoAccounts,
                          onToggle: () => setState(
                            () => _showDemoHelper = !_showDemoHelper,
                          ),
                          onSelectAccount: (user) {
                            if (_mode == _LoginMode.credentials) {
                              _usernameController.text = user.username;
                              _passwordController.text = '1234';
                              _submitCredentials();
                            } else {
                              _submitPin(user.pinCode);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );

          if (!isWide) return authWorkspace;

          return Row(
            children: [
              Expanded(
                flex: 42,
                child: LoginBrandPanel(
                  isOfflineMode: auth.isOfflineMode,
                  onToggleOffline: authNotifier.toggleOfflineSimulation,
                ),
              ),
              Container(width: 1, color: colors.border),
              Expanded(
                flex: 58,
                child: authWorkspace,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CompactMobileHeader extends StatelessWidget {
  const _CompactMobileHeader({required this.colors});

  final WatadColors colors;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: colors.accent,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Icon(
            Icons.grid_view_rounded,
            size: 17,
            color: colors.onAccent,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          'وتد — Watad ERP',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ],
    );
  }
}

class _DemoAccountsHelper extends StatelessWidget {
  const _DemoAccountsHelper({
    required this.isExpanded,
    required this.accounts,
    required this.onToggle,
    required this.onSelectAccount,
  });

  final bool isExpanded;
  final List<WatadUser> accounts;
  final VoidCallback onToggle;
  final ValueChanged<WatadUser> onSelectAccount;

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: onToggle,
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isExpanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  size: 16,
                  color: colors.textMuted,
                ),
                const SizedBox(width: 4),
                Text(
                  'حسابات تجريبية سريعة',
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: colors.textMuted),
                ),
              ],
            ),
          ),
        ),
        if (isExpanded)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final user in accounts)
                  InkWell(
                    onTap: () => onSelectAccount(user),
                    borderRadius: BorderRadius.circular(spacing.borderRadius),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: user.role.palette(colors).tintBg,
                        border: Border.all(
                          color: user.role.palette(colors).tintBorder,
                          width: 1,
                        ),
                        borderRadius:
                            BorderRadius.circular(spacing.borderRadius),
                      ),
                      child: Text(
                        '${user.role.labelAr} (${user.username})',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: user.role.palette(colors).primary,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
