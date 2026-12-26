import 'package:flutter/foundation.dart';

/// Lightweight env separation for Lingulia (dev / prod).
///
/// Dart-defines:
/// - `--dart-define=LINGULIA_ENV=dev|prod` (default: debug→dev, release→prod)
/// - `--dart-define=LINGULIA_FIREBASE_PROJECT=...` optional override label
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
