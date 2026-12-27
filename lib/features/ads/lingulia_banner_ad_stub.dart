import 'package:flutter/material.dart';

import 'package:LingoMate/core/config/monetization_config.dart';
import 'package:LingoMate/features/billing/billing_controller.dart';

/// Web cannot load AdMob. Keep a reserved container so the two eligible
/// screens can be checked, and collapse it when ads are removed.
class LinguliaBannerAd extends StatelessWidget {
  const LinguliaBannerAd({super.key, required this.slot});

  final LinguliaAdSlot slot;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: billingController,
      builder: (context, _) {
        if (billingController.adsRemoved) return const SizedBox.shrink();
        final label = slot == LinguliaAdSlot.translate
            ? 'Translate banner ad'
            : 'Games Hub banner ad';
        return Semantics(
          label: label,
          child: Container(
            key: Key(slot == LinguliaAdSlot.translate
                ? 'translate_banner_ad'
                : 'games_hub_banner_ad'),
            height: 50,
            alignment: Alignment.center,
            margin: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Text(
              'Advertisement',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        );
      },
    );
  }
}
