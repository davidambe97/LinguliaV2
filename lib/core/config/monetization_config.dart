import 'package:flutter/foundation.dart';

/// Store and ad identifiers. Real values come from dart-defines or
/// `--dart-define-from-file=monetization.local.json`, never from Git.
/// Development falls back to Google's official sample AdMob IDs.
/// Native AdMob **app** IDs are applied separately: Android Gradle reads
/// `monetization.local.json`, and iOS reads `AdMob.local.xcconfig` after
/// `bash tool/apply_local_admob.sh`. See SETUP.md.
///
/// RevenueCat project: https://app.revenuecat.com/projects/a4dc78bd/overview
/// Public SDK keys only. Never put a secret `sk_` key in Flutter.
class MonetizationConfig {
  static const revenueCatAppleKey =
      String.fromEnvironment('REVENUECAT_APPLE_API_KEY');
  static const revenueCatGoogleKey =
      String.fromEnvironment('REVENUECAT_GOOGLE_API_KEY');
  static const revenueCatTestKey =
      String.fromEnvironment('REVENUECAT_TEST_API_KEY');

  static const plusEntitlement = 'plus';
  static const adFreeEntitlement = 'ad_free';
  static const plusProduct = 'lingulia_plus_monthly';
  static const removeAdsProduct = 'lingulia_remove_ads';
  static const creditsProduct = 'lingulia_ai_credits_50';

  static const _androidAppId = String.fromEnvironment(
    'ADMOB_ANDROID_APP_ID',
    defaultValue: 'ca-app-pub-3940256099942544~3347511713',
  );
  static const _iosAppId = String.fromEnvironment(
    'ADMOB_IOS_APP_ID',
    defaultValue: 'ca-app-pub-3940256099942544~1458002511',
  );
  static const _translateAndroid = String.fromEnvironment(
    'ADMOB_TRANSLATE_BANNER_ANDROID',
    defaultValue: 'ca-app-pub-3940256099942544/6300978111',
  );
  static const _translateIos = String.fromEnvironment(
    'ADMOB_TRANSLATE_BANNER_IOS',
    defaultValue: 'ca-app-pub-3940256099942544/2934735716',
  );
  static const _gamesAndroid = String.fromEnvironment(
    'ADMOB_GAMES_BANNER_ANDROID',
    defaultValue: 'ca-app-pub-3940256099942544/9214589741',
  );
  static const _gamesIos = String.fromEnvironment(
    'ADMOB_GAMES_BANNER_IOS',
    defaultValue: 'ca-app-pub-3940256099942544/2435281174',
  );

  /// Debug builds may use the Test Store public key while the dashboard
  /// is unfinished. Release builds use only the platform public SDK key.
  static String get revenueCatSdkKey {
    if (kDebugMode && revenueCatTestKey.isNotEmpty) {
      return revenueCatTestKey;
    }
    return defaultTargetPlatform == TargetPlatform.iOS
        ? revenueCatAppleKey
        : revenueCatGoogleKey;
  }

  static bool get hasRevenueCatKey => revenueCatSdkKey.isNotEmpty;

  static String get admobAppId =>
      defaultTargetPlatform == TargetPlatform.iOS ? _iosAppId : _androidAppId;

  static String bannerUnitId(LinguliaAdSlot slot) {
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    switch (slot) {
      case LinguliaAdSlot.translate:
        return ios ? _translateIos : _translateAndroid;
      case LinguliaAdSlot.gamesHub:
        return ios ? _gamesIos : _gamesAndroid;
    }
  }
}

enum LinguliaAdSlot { translate, gamesHub }
