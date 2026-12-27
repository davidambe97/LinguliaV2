import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class BillingStatus {
  const BillingStatus({
    required this.plus,
    required this.adFree,
    required this.remaining,
    required this.used,
    required this.allowance,
    required this.purchasedCredits,
    required this.resetDate,
  });

  final bool plus;
  final bool adFree;
  final int remaining;
  final int used;
  final int allowance;
  final int purchasedCredits;
  final String resetDate;

  factory BillingStatus.fromMap(Map<String, dynamic> data) {
    final plus = data['plan'] == 'plus' || data['plus'] == true;
    return BillingStatus(
      plus: plus,
      adFree: data['adFree'] == true || plus,
      remaining: _asInt(data['remaining']),
      used: _asInt(data['used']),
      allowance: _asInt(data['monthlyAllowance']),
      purchasedCredits: _asInt(data['purchasedCredits'] ?? data['topUpCredits']),
      resetDate: (data['resetDate'] as String?) ?? '',
    );
  }

  static int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return 0;
  }
}

class BillingController extends ChangeNotifier {
  BillingStatus? status;
  bool loading = false;
  String? error;

  bool get adsRemoved => status?.adFree == true;

  void clear() {
    status = null;
    error = null;
    notifyListeners();
  }

  Future<BillingStatus?> refresh() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      status = null;
      notifyListeners();
      return null;
    }
    loading = true;
    error = null;
    notifyListeners();
    try {
      final result = await FirebaseFunctions.instance
          .httpsCallable(
            'getBillingStatus',
            options: HttpsCallableOptions(timeout: const Duration(seconds: 12)),
          )
          .call();
      if (FirebaseAuth.instance.currentUser?.uid != user.uid) return null;
      status = BillingStatus.fromMap(Map<String, dynamic>.from(result.data as Map));
      return status;
    } catch (_) {
      error = 'Could not load your package or AI credits. Try refreshing.';
      return status;
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}

final billingController = BillingController();
