import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart';

bool _ready = false;

bool get adsSdkReady => _ready;

Future<void> gatherAdConsent() async {
  final done = Completer<void>();
  ConsentInformation.instance.requestConsentInfoUpdate(
    ConsentRequestParameters(),
    () async {
      ConsentForm.loadAndShowConsentFormIfRequired((_) async {
        await _initializeAds();
        if (!done.isCompleted) done.complete();
      });
    },
    (_) async {
      await _initializeAds();
      if (!done.isCompleted) done.complete();
    },
  );
  await done.future.timeout(const Duration(seconds: 12), onTimeout: () {});
}

Future<void> showAdPrivacyOptions() async {
  final available = await ConsentInformation.instance.isConsentFormAvailable();
  if (!available) return;
  ConsentForm.showPrivacyOptionsForm((_) {});
}

Future<void> _initializeAds() async {
  if (_ready) return;
  await MobileAds.instance.initialize();
  _ready = true;
}
