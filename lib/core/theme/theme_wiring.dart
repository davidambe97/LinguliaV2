import 'package:flutter/material.dart';

/// Placeholder ThemeController API matching PR #2 (`lib/theme/theme_controller.dart`).
///
/// Dual Cosmic/Aurora themes land on `cursor/lingulia-dual-themes-3c18`.
/// Do **not** put real theme tokens here — leave `lib/theme/` for that PR.
///
/// After merging PR #2, switch `lib/app/lingulia_app.dart` to import
/// `package:LingoMate/theme/theme_controller.dart` and delete this file.
class ThemeController extends ChangeNotifier {
  ThemeController();

  ThemeMode _mode = ThemeMode.system;
  String? previewScreen;

  ThemeMode get mode => _mode;

  ThemeData get lightTheme => ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3D5AFE)),
        useMaterial3: true,
        brightness: Brightness.light,
      );

  ThemeData get darkTheme => ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFB026FF),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        brightness: Brightness.dark,
      );

  Future<void> load() async {
    // No-op until real ThemeController from PR #2 is merged.
    notifyListeners();
  }

  Future<void> setMode(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
  }
}

/// Global controller used by MaterialApp until theme PR lands.
final themeController = ThemeController();
