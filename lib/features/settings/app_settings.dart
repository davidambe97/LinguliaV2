import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/features/billing/billing_controller.dart';
import 'package:LingoMate/features/phrase_management/phrase_history_screen.dart';
import 'package:LingoMate/features/settings/account_privacy_screen.dart';
import 'package:LingoMate/features/settings/appearance_screen.dart';
import 'package:LingoMate/features/settings/billing_screen.dart';
import 'package:LingoMate/features/settings/help.dart';
import 'package:LingoMate/features/settings/main_language_tile.dart';
import 'package:LingoMate/features/settings/notification_settings_screen.dart';
import 'package:LingoMate/features/settings/pronunciation_settings.dart';
import 'package:LingoMate/features/settings/settings_chrome.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/theme/app_theme.dart';
import 'package:LingoMate/theme/theme_controller.dart';

class AppSettings extends StatefulWidget {
  static const id = 'AppSettings';

  const AppSettings({super.key, this.embeddedInShell = false});

  /// When true, Settings is shown inside MainShell (Home affordance, no stack back).
  final bool embeddedInShell;

  @override
  State<AppSettings> createState() => _AppSettingsState();
}

class _AppSettingsState extends State<AppSettings> {
  @override
  void initState() {
    super.initState();
    if (Firebase.apps.isNotEmpty) {
      billingController.refresh();
    }
  }

  void _openPhraseHistory() {
    if (Firebase.apps.isEmpty || FirebaseAuth.instance.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to view phrase history.')),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PhraseHistoryScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: widget.embeddedInShell
            ? const LearnHomeButton()
            : const BackOrLearnHomeLeading(backTooltip: 'Back'),
        centerTitle: true,
        title: const Text('Settings'),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([themeController, billingController]),
        builder: (context, _) {
          return SettingsPageBody(
            children: [
              const _BillingHeroCard(),
              const SettingsSectionHeader('Preferences'),
              SettingsGroupCard(
                children: [
                  const MainLanguageTile(),
                  const PronunciationSettingsTile(),
                  SettingsNavRow(
                    key: const Key('settings_appearance_row'),
                    icon: Icons.palette_outlined,
                    label: 'Appearance',
                    value: themeController.family.label,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const AppearanceScreen(),
                      ),
                    ),
                  ),
                  SettingsNavRow(
                    key: const Key('settings_notifications_row'),
                    icon: Icons.notifications_outlined,
                    label: 'Notifications',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const NotificationSettingsScreen(),
                      ),
                    ),
                  ),
                ],
              ),
              const SettingsSectionHeader('Library'),
              SettingsGroupCard(
                children: [
                  SettingsNavRow(
                    key: const Key('settings_phrase_history_row'),
                    icon: Icons.history,
                    label: 'Phrase history',
                    onTap: _openPhraseHistory,
                  ),
                ],
              ),
              const SettingsSectionHeader('Support & account'),
              SettingsGroupCard(
                children: [
                  SettingsNavRow(
                    key: const Key('settings_help_row'),
                    icon: Icons.help_outline,
                    label: 'Help',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => HelpSection()),
                    ),
                  ),
                  SettingsNavRow(
                    key: const Key('settings_account_privacy_row'),
                    icon: Icons.verified_user_outlined,
                    label: 'Account & privacy',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const AccountPrivacyScreen(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: LinguliaTokens.spaceXl),
              Center(
                child: Text(
                  'Lingulia',
                  style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .primary
                        .withValues(alpha: 0.7),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _BillingHeroCard extends StatelessWidget {
  const _BillingHeroCard();

  @override
  Widget build(BuildContext context) {
    final status = billingController.status;
    final planLabel = status == null
        ? 'Lingulia'
        : (status.plus ? 'Lingulia Plus' : 'Lingulia Free');
    final detail = status == null
        ? 'Billing & AI credits'
        : '${status.remaining} AI credits remaining';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('settings_billing_hero'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const BillingScreen()),
        ),
        borderRadius: BorderRadius.circular(LinguliaTokens.radiusLg),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinguliaTokens.brandGradient,
            borderRadius: BorderRadius.circular(LinguliaTokens.radiusLg),
            boxShadow: LinguliaTokens.softShadow(
              dark: Theme.of(context).brightness == Brightness.dark,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 14, 18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        planLabel,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              detail,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Icon(Icons.chevron_right, color: Colors.white),
                        ],
                      ),
                      if (status != null) ...[
                        const SizedBox(height: 4),
                        const Text(
                          'Billing & AI credits',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const _PlanetMark(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlanetMark extends StatelessWidget {
  const _PlanetMark();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      height: 72,
      child: CustomPaint(painter: _PlanetPainter()),
    );
  }
}

class _PlanetPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(
      center,
      18,
      Paint()..color = Colors.white.withValues(alpha: 0.92),
    );
    canvas.drawCircle(
      center.translate(-4, -3),
      18,
      Paint()..color = const Color(0xFFD9CCFF).withValues(alpha: 0.55),
    );
    final ring = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-0.5);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 54, height: 18),
      ring,
    );
    canvas.restore();
    final star = Paint()..color = Colors.white.withValues(alpha: 0.9);
    canvas.drawCircle(Offset(size.width * 0.18, size.height * 0.22), 1.6, star);
    canvas.drawCircle(Offset(size.width * 0.82, size.height * 0.28), 1.3, star);
    canvas.drawCircle(Offset(size.width * 0.74, size.height * 0.78), 1.5, star);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
