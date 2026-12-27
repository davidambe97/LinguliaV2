import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/shared/widgets/lingulia_chrome.dart';

class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  late Future<_BillingStatus?> _status;

  @override
  void initState() {
    super.initState();
    _status = _load();
  }

  Future<_BillingStatus?> _load() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    final result = await FirebaseFunctions.instance
        .httpsCallable('getBillingStatus',
            options: HttpsCallableOptions(timeout: const Duration(seconds: 12)))
        .call();
    final data = Map<String, dynamic>.from(result.data as Map);
    if (FirebaseAuth.instance.currentUser?.uid != user.uid) return null;
    return _BillingStatus(
      plus: data['plan'] == 'plus',
      remaining: data['remaining'] as int,
      allowance: data['monthlyAllowance'] as int,
    );
  }

  void _refresh() {
    final refreshing = _load();
    setState(() {
      _status = refreshing;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: const BackOrLearnHomeLeading(),
          title: const Text('Billing'),
          actions: [
            IconButton(
              tooltip: 'Refresh balance',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 800),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  FutureBuilder<_BillingStatus?>(
                    future: _status,
                    builder: (context, snapshot) {
                      final loading =
                          snapshot.connectionState != ConnectionState.done;
                      final data = loading ? null : snapshot.data;
                      return _panel(
                        context,
                        children: [
                          Text('Current package',
                              style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          if (loading)
                            const Text('Loading AI credit balance…')
                          else if (snapshot.hasError)
                            const Text(
                                'Could not load your package or AI credits. Try refreshing.')
                          else if (data == null)
                            const Text(
                                'Sign in to see your package and balance.')
                          else ...[
                            Text(data.plus ? 'Lingulia Plus' : 'Lingulia Free'),
                            Text('${data.remaining} AI credits remaining',
                                style: TextStyle(
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                    fontWeight: FontWeight.w700)),
                            Text(
                                '${data.allowance} included per month · Resets monthly (UTC)'),
                          ],
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  _offer(
                    context,
                    title: 'Lingulia Free',
                    price: '£0',
                    icon: Icons.menu_book_outlined,
                    features: const [
                      'Unlimited on-device translations',
                      'Personal dictionary',
                      'Vocabulary notifications',
                      'Word of the Day',
                      'Collections and daily reviews',
                      'Sudoku and Hangman',
                      '5 AI credits per month',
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
                      'AI-generated practice sessions',
                      'Personalised sentence generation',
                      'Advanced contextual translations',
                      'Grammar corrections and explanations',
                      'Custom learning scenarios',
                    ],
                  ),
                  const SizedBox(height: 16),
                  _panel(context, children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.bolt_outlined,
                          color: Theme.of(context).colorScheme.primary),
                      title: const Text('AI credit top-up'),
                      subtitle: const Text(
                          '50 additional AI credits · no subscription required'),
                      trailing: const Text('£0.99'),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  const Text(
                    'Checkout is not connected. No purchases are available. '
                    'On-device translation and some Plus features are planned. '
                    'Standard translation is available and uses no AI credits.',
                  ),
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

class _BillingStatus {
  const _BillingStatus({
    required this.plus,
    required this.remaining,
    required this.allowance,
  });

  final bool plus;
  final int remaining;
  final int allowance;
}
