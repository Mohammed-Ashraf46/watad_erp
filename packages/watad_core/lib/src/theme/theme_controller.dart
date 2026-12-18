import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'watad_theme_builder.dart';
import 'watad_theme_enums.dart';

/// Riverpod notifier managing [ThemeSettings] across Watad ERP.
class ThemeController extends Notifier<ThemeSettings> {
  @override
  ThemeSettings build() => const ThemeSettings();

  void setThemeMode(WatadThemeMode mode) {
    if (state.mode == mode) return;
    state = state.copyWith(mode: mode);
  }

  void cycleThemeMode() {
    state = state.copyWith(mode: state.mode.next);
  }

  void setAccent(WatadAccent accent) {
    if (state.accent == accent) return;
    state = state.copyWith(accent: accent);
  }

  void setDensity(WatadDensity density) {
    if (state.density == density) return;
    state = state.copyWith(density: density);
  }

  void cycleDensity() {
    state = state.copyWith(density: state.density.next);
  }
}

/// Global provider for Watad ERP's theme, accent, and density configuration.
final themeControllerProvider =
    NotifierProvider<ThemeController, ThemeSettings>(ThemeController.new);
