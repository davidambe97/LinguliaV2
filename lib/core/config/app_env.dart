import 'package:flutter/foundation.dart';

/// Lightweight env separation for Lingulia (dev / prod).
///
/// Dart-defines:
/// - `--dart-define=LINGULIA_ENV=dev|prod` (default: debug→dev, release→prod)
/// - `--dart-define=LINGULIA_FIREBASE_PROJECT=...` optional override label
/// - `--dart-define=PREVIEW_SCREEN=hangman|play|…` unsigned preview route
///   (iOS sim / non-web; same values as web `?screen=`)
///
/// See store doc: docs/lingulia-env-separation.md
enum AppEnvironment { dev, prod }

class AppEnv {
  AppEnv._();

  static const String _envDefine =
      String.fromEnvironment('LINGULIA_ENV', defaultValue: '');
  static const String firebaseProjectLabel = String.fromEnvironment(
    'LINGULIA_FIREBASE_PROJECT',
    defaultValue: 'central-octane-440120-e8',
  );

  /// Unsigned preview deep route from `--dart-define=PREVIEW_SCREEN=…`.
  /// Empty when unset (normal app launch).
  static const String previewScreen = String.fromEnvironment(
    'PREVIEW_SCREEN',
    defaultValue: '',
  );

  /// True when a preview screen dart-define is active (skip iOS notif prompts).
  static bool get isPreviewLaunch => previewScreen.isNotEmpty;

  static AppEnvironment get current {
    switch (_envDefine.toLowerCase()) {
      case 'dev':
      case 'development':
        return AppEnvironment.dev;
      case 'prod':
      case 'production':
        return AppEnvironment.prod;
      default:
        return kReleaseMode ? AppEnvironment.prod : AppEnvironment.dev;
    }
  }

  static bool get isDev => current == AppEnvironment.dev;
  static bool get isProd => current == AppEnvironment.prod;

  static String get label => current == AppEnvironment.dev ? 'dev' : 'prod';
}
