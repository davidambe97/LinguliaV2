import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'package:LingoMate/core/config/monetization_config.dart';
import 'package:LingoMate/features/ads/ad_consent.dart';
import 'package:LingoMate/features/billing/billing_controller.dart';

class LinguliaBannerAd extends StatefulWidget {
  const LinguliaBannerAd({super.key, required this.slot});

  final LinguliaAdSlot slot;

  @override
  State<LinguliaBannerAd> createState() => _LinguliaBannerAdState();
}

class _LinguliaBannerAdState extends State<LinguliaBannerAd> {
  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    billingController.addListener(_onBilling);
    _load();
  }

  @override
  void dispose() {
    billingController.removeListener(_onBilling);
    _ad?.dispose();
    super.dispose();
  }

  void _onBilling() {
    if (billingController.adsRemoved) {
      _ad?.dispose();
      _ad = null;
      _loaded = false;
    } else if (_ad == null) {
      _load();
    }
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    if (billingController.adsRemoved || !adsSdkReady) return;
    final ad = BannerAd(
      adUnitId: MonetizationConfig.bannerUnitId(widget.slot),
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted || billingController.adsRemoved) {
            ad.dispose();
            return;
          }
          setState(() {
            _ad = ad as BannerAd;
            _loaded = true;
          });
        },
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          if (mounted) {
            setState(() {
              _ad = null;
              _loaded = false;
            });
          }
        },
      ),
    );
    await ad.load();
  }

  @override
  Widget build(BuildContext context) {
    if (billingController.adsRemoved || !_loaded || _ad == null) {
      return const SizedBox.shrink();
    }
    final label = widget.slot == LinguliaAdSlot.translate
        ? 'Translate banner ad'
        : 'Games Hub banner ad';
    return Semantics(
      label: label,
      child: SizedBox(
        key: Key(widget.slot == LinguliaAdSlot.translate
            ? 'translate_banner_ad'
            : 'games_hub_banner_ad'),
        width: _ad!.size.width.toDouble(),
        height: _ad!.size.height.toDouble(),
        child: AdWidget(ad: _ad!),
      ),
    );
  }
}
