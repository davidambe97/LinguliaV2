import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/core/config/monetization_config.dart';
import 'package:LingoMate/features/billing/billing_controller.dart';
import 'package:LingoMate/features/billing/purchase_service.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/shared/widgets/lingulia_chrome.dart';

class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  String? _message;

  @override
  void initState() {
    super.initState();
    billingController.refresh();
  }

  Future<void> _run(Future<PurchaseResult> Function() action) async {
    final result = await action();
    if (!mounted) return;
    setState(() => _message = result.message);
    await billingController.refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const BackOrLearnHomeLeading(),
          title: const Text('Billing'),
          actions: [
            IconButton(
              tooltip: 'Refresh balance',
              onPressed: billingController.refresh,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: ListenableBuilder(
                listenable: billingController,
                builder: (context, _) {
                  final loading = billingController.loading;
                  final data = billingController.status;
                  final signedIn = FirebaseAuth.instance.currentUser != null;
                  return ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      _panel(
                        context,
                        children: [
                          Text('Current plan',
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          if (loading && data == null)
                            const Text('Loading AI credit balance…')
                          else if (billingController.error != null &&
                              data == null)
                            Text(billingController.error!)
                          else if (!signedIn || data == null)
                            const Text(
                                'Sign in to see your package and balance.')
                          else ...[
                            Text(data.plus ? 'Lingulia Plus' : 'Lingulia Free'),
                            Text(
                              '${data.used} AI credits used · ${data.remaining} remaining',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${data.allowance} included this month · Resets ${data.resetDate} (UTC)',
                            ),
                            Text(
                              'Purchased credits: ${data.purchasedCredits}',
                            ),
                            if (data.plus)
                              const Text(
                                'Plus includes an ad-free experience.',
                              ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 16),
                      _offer(
                        context,
                        title: 'Lingulia Free',
                        price: '£0',
                        icon: Icons.menu_book_outlined,
                        features: const [
                          'All core learning features',
                          'Standard translations and pronunciation',
                          '50 AI credits after sign up',
                          'Then 10 AI credits each month',
                          'Ads on Translate and Games Hub only',
                        ],
                      ),
                      const SizedBox(height: 16),
                      _offer(
                        context,
                        title: 'Lingulia Plus',
                        price: '£1.99',
                        icon: Icons.auto_awesome_outlined,
                        highlighted: true,
                        features: const [
                          'Everything in Free',
                          '100 AI credits per month',
                          'Advanced AI Practice',
                          'Sentence Builder',
                          'Grammar explanations',
                          'Contextual translations',
                          'Ads removed automatically',
                        ],
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        key: const Key('billing_upgrade_plus'),
                        onPressed: () => _run(
                          () => purchaseService.buy(
                            MonetizationConfig.plusProduct,
                          ),
                        ),
                        child: const Text('Upgrade to Plus'),
                      ),
                      if (data?.adFree != true) ...[
                        const SizedBox(height: 16),
                        _panel(context, children: [
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.block_outlined,
                                color: Theme.of(context).colorScheme.primary),
                            title: const Text('Remove Ads'),
                            subtitle: const Text(
                              '£2.99 one-time · permanently removes ads · no subscription',
                            ),
                            trailing: const Text('£2.99'),
                          ),
                          FilledButton.tonal(
                            key: const Key('billing_remove_ads'),
                            onPressed: () => _run(
                              () => purchaseService.buy(
                                MonetizationConfig.removeAdsProduct,
                              ),
                            ),
                            child: const Text('Remove Ads'),
                          ),
                        ]),
                      ],
                      const SizedBox(height: 16),
                      _panel(context, children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.bolt_outlined,
                              color: Theme.of(context).colorScheme.primary),
                          title: const Text('AI credit top-up'),
                          subtitle: const Text(
                            '50 additional AI credits · purchased credits do not expire at the monthly reset',
                          ),
                          trailing: const Text('£0.99'),
                        ),
                        FilledButton.tonal(
                          key: const Key('billing_top_up'),
                          onPressed: () => _run(
                            () => purchaseService.buy(
                              MonetizationConfig.creditsProduct,
                            ),
                          ),
                          child: const Text('Buy 50 AI credits'),
                        ),
                      ]),
                      const SizedBox(height: 16),
                      _panel(context, children: [
                        ListTile(
                          key: const Key('billing_manage_subscription'),
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Manage subscription'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _run(purchaseService.manage),
                        ),
                        ListTile(
                          key: const Key('billing_restore_purchases'),
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Restore purchases'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _run(purchaseService.restore),
                        ),
                      ]),
                      const SizedBox(height: 16),
                      Text(
                        MonetizationConfig.hasRevenueCatKey
                            ? 'Plus includes an ad-free experience. Plus subscribers never pay separately to remove ads.'
                            : 'Checkout is waiting for the RevenueCat public SDK key from config. No purchases are available. Plus includes an ad-free experience.',
                      ),
                      if (_message != null) ...[
                        const SizedBox(height: 8),
                        Text(_message!),
                      ],
                      const SizedBox(height: 16),
                      _panel(context, children: [
                        Text('What uses AI credits?',
                            style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 8),
                        const Text('Generate a practice session: 1'),
                        const Text('Generate a sentence exercise with AI: 1'),
                        const Text('Grammar explanation: 1'),
                        const Text('Advanced contextual translation: 1'),
                        const Text('Replay a saved AI exercise: 0'),
                        const Text('Standard translation: 0'),
                        const Text('Play Sentence Builder from saved words: 0'),
                      ]),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );

  Widget _offer(
    BuildContext context, {
    required String title,
    required String price,
    required IconData icon,
    required List<String> features,
    bool highlighted = false,
  }) {
    final theme = Theme.of(context);
    final foreground = highlighted ? Colors.white : theme.colorScheme.onSurface;
    final accent = highlighted ? Colors.white : theme.colorScheme.primary;
    return _panel(context, highlighted: highlighted, children: [
      Row(
        children: [
          Icon(icon, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(title,
                style: theme.textTheme.titleLarge
                    ?.copyWith(color: foreground, fontWeight: FontWeight.w700)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(price,
                  style: theme.textTheme.titleLarge?.copyWith(
                      color: foreground, fontWeight: FontWeight.w700)),
              if (highlighted)
                const Text('per month', style: TextStyle(color: Colors.white)),
            ],
          ),
        ],
      ),
      Divider(height: 28, color: foreground.withValues(alpha: 0.22)),
      for (final feature in features)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Icon(highlighted ? Icons.check : Icons.check_circle_outline,
                size: 16, color: highlighted ? Colors.white : Colors.green),
            const SizedBox(width: 8),
            Expanded(child: Text(feature, style: TextStyle(color: foreground))),
          ]),
        ),
    ]);
  }

  Widget _panel(BuildContext context,
      {required List<Widget> children, bool highlighted = false}) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: highlighted ? linguliaHeaderColor(context) : scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: highlighted
                ? Colors.transparent
                : scheme.outlineVariant.withValues(alpha: 0.65)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}
