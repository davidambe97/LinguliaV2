import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/features/ads/ad_consent.dart';
import 'package:LingoMate/features/billing/billing_controller.dart';
import 'package:LingoMate/features/billing/purchase_service.dart';

class MonetizationBootstrap extends StatefulWidget {
  const MonetizationBootstrap({super.key, required this.child});

  final Widget child;

  @override
  State<MonetizationBootstrap> createState() => _MonetizationBootstrapState();
}

class _MonetizationBootstrapState extends State<MonetizationBootstrap> {
  StreamSubscription<User?>? _auth;

  @override
  void initState() {
    super.initState();
    unawaited(gatherAdConsent());
    _auth = FirebaseAuth.instance.authStateChanges().listen((user) async {
      if (user == null) {
        billingController.clear();
        return;
      }
      await purchaseService.start(user.uid);
      await billingController.refresh();
    });
  }

  @override
  void dispose() {
    _auth?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
