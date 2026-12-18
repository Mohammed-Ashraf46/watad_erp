import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:watad_core/watad_core.dart';
import 'features/auth/models/auth_models.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/auth/state/auth_controller.dart';
import 'src/shell/workspace_shell.dart';
import 'src/workspace/workspace_notifier.dart';

void main() {
  runApp(
    const ProviderScope(
      child: WatadDesktopApp(),
    ),
  );
}

class WatadDesktopApp extends ConsumerWidget {
  const WatadDesktopApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeSettings = ref.watch(themeControllerProvider);
    final themeData = WatadThemeBuilder.build(themeSettings);
    final authState = ref.watch(authControllerProvider);

    ref.listen<AuthState>(authControllerProvider, (previous, next) {
      if (previous?.status == AuthStatus.unauthenticated &&
          next.status == AuthStatus.authenticated &&
          next.openPosZenOnLogin) {
        ref.read(workspaceProvider.notifier).toggleZenMode(openPosIfNeeded: true);
      } else if (next.status == AuthStatus.unauthenticated &&
          ref.read(workspaceProvider).isZenMode) {
        ref.read(workspaceProvider.notifier).toggleZenMode();
      }
    });

    return MaterialApp(
      title: 'وتد ERP | Watad Desktop',
      debugShowCheckedModeBanner: false,
      theme: themeData,
      themeAnimationDuration: Duration.zero,
      locale: const Locale('ar'),
      supportedLocales: const [
        Locale('ar'),
        Locale('en'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: authState.status == AuthStatus.unauthenticated
          ? const LoginScreen()
          : const WorkspaceShell(),
    );
  }
}
