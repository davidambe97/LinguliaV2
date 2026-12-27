class PurchaseResult {
  const PurchaseResult({required this.ok, required this.message});

  final bool ok;
  final String message;
}

class PurchaseService {
  Future<void> start(String uid) async {}

  Future<PurchaseResult> buy(String productId) async {
    return const PurchaseResult(
      ok: false,
      message:
          'Purchases need David’s RevenueCat public SDK keys on iOS or Android.',
    );
  }

  Future<PurchaseResult> restore() async {
    return const PurchaseResult(
      ok: false,
      message:
          'Restore needs David’s RevenueCat public SDK keys on iOS or Android.',
    );
  }

  Future<PurchaseResult> manage() async {
    return const PurchaseResult(
      ok: false,
      message: 'Subscription management is available in the store app.',
    );
  }
}

final purchaseService = PurchaseService();
