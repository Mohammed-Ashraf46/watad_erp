import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import '../state/auth_controller.dart';

/// Solid matte Session Lock Overlay preserving all open workspace tabs and
/// floating MDI windows underneath.
class SessionLockOverlay extends ConsumerStatefulWidget {
  const SessionLockOverlay({super.key});

  @override
  ConsumerState<SessionLockOverlay> createState() => _SessionLockOverlayState();
}

class _SessionLockOverlayState extends ConsumerState<SessionLockOverlay> {
  final TextEditingController _unlockController = TextEditingController();
  final FocusNode _unlockFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _unlockFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _unlockController.dispose();
    _unlockFocusNode.dispose();
    super.dispose();
  }

  void _submitUnlock() {
    final ok = ref
        .read(authControllerProvider.notifier)
        .unlockSession(_unlockController.text);
    if (ok) {
      _unlockController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.watadColors;
    final spacing = context.watadSpacing;
    final textTheme = Theme.of(context).textTheme;
    final auth = ref.watch(authControllerProvider);
    final authNotifier = ref.read(authControllerProvider.notifier);
    final user = auth.currentUser;
    if (user == null) return const SizedBox.shrink();

    final rolePalette = user.role.palette(colors);

    return GestureDetector(
      onTap: () {},
      child: Container(
        color: colors.scrim,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: Container(
          width: 400,
          padding: EdgeInsets.all(spacing.xl),
          decoration: BoxDecoration(
            color: colors.panel,
            border: Border.all(color: colors.borderStrong, width: 1),
            borderRadius: BorderRadius.circular(spacing.borderRadius + 2),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: rolePalette.tintBg,
                      border: Border.all(color: rolePalette.tintBorder, width: 1),
                      borderRadius: BorderRadius.circular(spacing.borderRadius),
                    ),
                    child: Icon(
                      Icons.lock_outline,
                      size: 20,
                      color: rolePalette.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('الجلسة مقفلة', style: textTheme.titleMedium),
                        Text(
                          '${user.fullName} • ${user.terminalCode}',
                          style: context.tabularStyle(textTheme.labelSmall),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: rolePalette.tintBg,
                      border: Border.all(color: rolePalette.tintBorder, width: 1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      user.role.labelAr,
                      style: textTheme.labelSmall?.copyWith(
                        color: rolePalette.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: spacing.lg),
              WatadTextField(
                controller: _unlockController,
                focusNode: _unlockFocusNode,
                label: 'رمز PIN أو كلمة المرور',
                hintText: 'أدخل الرمز لفتح الجلسة',
                obscureText: true,
                prefixIcon: const Icon(Icons.key_outlined, size: 17),
                onChanged: (_) => authNotifier.clearError(),
                onSubmitted: (_) => _submitUnlock(),
              ),
              if (auth.errorMessage != null) ...[
                SizedBox(height: spacing.sm),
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
                    borderRadius: BorderRadius.circular(spacing.borderRadius),
                  ),
                  child: Text(
                    auth.errorMessage!,
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.rose.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              SizedBox(height: spacing.md),
              SizedBox(
                height: 38,
                child: FilledButton.icon(
                  onPressed: _submitUnlock,
                  icon: const Icon(Icons.lock_open_outlined, size: 16),
                  label: const Text('فتح الجلسة'),
                ),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: authNotifier.logout,
                icon: const Icon(Icons.switch_account_outlined, size: 16),
                label: const Text('تبديل المستخدم'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
