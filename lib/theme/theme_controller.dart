import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:LingoMate/core/config/app_env.dart';

import 'app_theme.dart';

class ThemeController extends ChangeNotifier {
  ThemeController();

  static const _familyKey = 'lingulia_theme_family';
  static const _modeKey = 'lingulia_theme_mode';

  LinguliaThemeFamily _family = LinguliaThemeFamily.cosmic;
  ThemeMode _mode = ThemeMode.system;
  Future<void> _writeQueue = Future.value();
  int _writeGeneration = 0;

  /// Optional first-route hint for web preview screenshots (`?screen=settings`).
  String? previewScreen;

  /// Switch unsigned web preview route (e.g. Hangman → Play hub).
  void setPreviewScreen(String? screen) {
    if (previewScreen == screen) return;
    previewScreen = screen;
    notifyListeners();
  }

  LinguliaThemeFamily get family => _family;
  ThemeMode get mode => _mode;

  ThemeData get lightTheme =>
      LinguliaThemes.themeFor(family: _family, brightness: Brightness.light);

  ThemeData get darkTheme =>
      LinguliaThemes.themeFor(family: _family, brightness: Brightness.dark);

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _family = LinguliaThemeFamilyX.fromStorage(prefs.getString(_familyKey));
      final modeName = prefs.getString(_modeKey);
      _mode = ThemeMode.values.firstWhere(
        (m) => m.name == modeName,
        orElse: () => ThemeMode.system,
      );
    } catch (e, st) {
      debugPrint('ThemeController.load failed; using defaults: $e\n$st');
      _family = LinguliaThemeFamily.cosmic;
      _mode = ThemeMode.system;
    }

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
    // iOS/Android sim smoke: --dart-define=PREVIEW_SCREEN=hangman
    // Wins over web query when both are set so CI can pin a route.
    if (AppEnv.previewScreen.isNotEmpty) {
      previewScreen = AppEnv.previewScreen;
    }
    notifyListeners();
  }

  Future<void> setFamily(LinguliaThemeFamily family) async {
    _family = family;
    notifyListeners();
    await _persistLatest();
  }

  Future<void> setMode(ThemeMode mode) async {
    _mode = mode;
    notifyListeners();
    await _persistLatest();
  }

  /// Serializes preference writes and always persists the latest in-memory state
  /// so rapid selection changes (including reverting) cannot race.
  Future<void> _persistLatest() {
    final generation = ++_writeGeneration;
    _writeQueue = _writeQueue.then((_) async {
      if (generation != _writeGeneration) return;
      try {
        final prefs = await SharedPreferences.getInstance();
        if (generation != _writeGeneration) return;
        final familyOk = await prefs.setString(_familyKey, _family.storageKey);
        final modeOk = await prefs.setString(_modeKey, _mode.name);
        if (!familyOk || !modeOk) {
          debugPrint(
            'Theme preference write reported failure '
            '(familyOk=$familyOk, modeOk=$modeOk).',
          );
        }
      } catch (e, st) {
        debugPrint('Theme preference write failed: $e\n$st');
      }
    });
    return _writeQueue;
  }
}

/// Global controller used by MaterialApp + Settings.
final themeController = ThemeController();
