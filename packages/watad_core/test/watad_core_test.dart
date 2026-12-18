import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:watad_core/watad_core.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  test('ThemeController defaults and cycles theme mode and density', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final initial = container.read(themeControllerProvider);
    expect(initial.mode, WatadThemeMode.enterpriseDark);
    expect(initial.accent, WatadAccent.corporateBlue);
    expect(initial.density, WatadDensity.balanced);

    container.read(themeControllerProvider.notifier).cycleThemeMode();
    expect(
      container.read(themeControllerProvider).mode,
      WatadThemeMode.enterpriseLight,
    );

    container.read(themeControllerProvider.notifier).setDensity(WatadDensity.compact);
    expect(
      container.read(themeControllerProvider).density,
      WatadDensity.compact,
    );

    final theme = WatadThemeBuilder.build(container.read(themeControllerProvider));
    expect(theme.extension<WatadColors>(), isNotNull);
    expect(theme.extension<WatadSpacing>(), isNotNull);
  });
}
