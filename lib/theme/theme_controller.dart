import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_theme.dart';

class ThemeController extends ChangeNotifier {
  ThemeController();

  static const _familyKey = 'lingulia_theme_family';
  static const _modeKey = 'lingulia_theme_mode';

  LinguliaThemeFamily _family = LinguliaThemeFamily.cosmic;
  ThemeMode _mode = ThemeMode.system;

  /// Optional first-route hint for web preview screenshots (`?screen=settings`).
  String? previewScreen;

  LinguliaThemeFamily get family => _family;
  ThemeMode get mode => _mode;

  ThemeData get lightTheme =>
      LinguliaThemes.themeFor(family: _family, brightness: Brightness.light);

  ThemeData get darkTheme =>
      LinguliaThemes.themeFor(family: _family, brightness: Brightness.dark);

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _family = LinguliaThemeFamilyX.fromStorage(prefs.getString(_familyKey));
    final modeName = prefs.getString(_modeKey);
    _mode = ThemeMode.values.firstWhere(
      (m) => m.name == modeName,
      orElse: () => ThemeMode.system,
    );

    // Web preview helpers: /?theme=cosmic&mode=dark&screen=settings
    if (kIsWeb) {
      final q = Uri.base.queryParameters;
      if (q['theme'] != null) {
        _family = LinguliaThemeFamilyX.fromStorage(q['theme']);
      }
      if (q['mode'] != null) {
        _mode = ThemeMode.values.firstWhere(
          (m) => m.name == q['mode'],
          orElse: () => _mode,
        );
      }
      previewScreen = q['screen'];
    }
    notifyListeners();
  }

  Future<void> setFamily(LinguliaThemeFamily family) async {
    if (_family == family) return;
    _family = family;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_familyKey, family.storageKey);
  }

  Future<void> setMode(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_modeKey, mode.name);
  }
}

/// Global controller used by MaterialApp + Settings.
final themeController = ThemeController();
