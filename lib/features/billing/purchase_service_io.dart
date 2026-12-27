import 'dart:io';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import 'package:LingoMate/core/config/monetization_config.dart';
import 'package:LingoMate/features/billing/billing_controller.dart';

class PurchaseResult {
  const PurchaseResult({required this.ok, required this.message});

  final bool ok;
  final String message;
}

class PurchaseService {
  bool _started = false;

  Future<void> start(String uid) async {
    final key = MonetizationConfig.revenueCatSdkKey;
    if (key.isEmpty) return;
    if (!_started) {
      await Purchases.setLogLevel(kDebugMode ? LogLevel.debug : LogLevel.info);
      final configuration = PurchasesConfiguration(key)..appUserID = uid;
      await Purchases.configure(configuration);
      _started = true;
    } else {
      await Purchases.logIn(uid);
    }
  }

  Future<PurchaseResult> buy(String productId) async {
    if (!_started) {
      return const PurchaseResult(
        ok: false,
        message:
            'Add the RevenueCat public SDK keys before purchases can start.',
      );
    }
    try {
      final offerings = await Purchases.getOfferings();
      Package? match;
      for (final offering in offerings.all.values) {
        for (final package in offering.availablePackages) {
          if (package.storeProduct.identifier == productId) {
            match = package;
            break;
          }
        }
      }
      if (match == null) {
        return PurchaseResult(
          ok: false,
          message: 'The store product $productId is not available yet.',
        );
      }
      await Purchases.purchase(PurchaseParams.package(match));
      await _sync();
      return const PurchaseResult(ok: true, message: 'Purchase completed.');
    } catch (_) {
      return const PurchaseResult(
        ok: false,
        message: 'The purchase did not complete.',
      );
    }
  }

  Future<PurchaseResult> restore() async {
    if (!_started) {
      return const PurchaseResult(
        ok: false,
        message: 'Add the RevenueCat public SDK keys before restoring.',
      );
    }
    try {
      await Purchases.restorePurchases();
      await _sync();
      return const PurchaseResult(ok: true, message: 'Purchases restored.');
    } catch (_) {
      return const PurchaseResult(
        ok: false,
        message: 'Could not restore purchases.',
      );
    }
  }

  Future<PurchaseResult> manage() async {
    return PurchaseResult(
      ok: true,
      message: Platform.isIOS
          ? 'Manage Lingulia Plus in Apple ID subscriptions.'
          : 'Manage Lingulia Plus in Google Play subscriptions.',
    );
  }

  Future<void> _sync() async {
    try {
      await FirebaseFunctions.instance.httpsCallable('syncStorePurchases').call();
    } catch (_) {
      // Billing status still refreshes from Firebase after the next open.
    }
    await billingController.refresh();
  }
}

final purchaseService = PurchaseService();
