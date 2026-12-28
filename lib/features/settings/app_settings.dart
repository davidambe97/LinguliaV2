import 'package:flutter/material.dart';

import 'package:LingoMate/core/auth/auth_service.dart';
import 'package:LingoMate/features/ads/ad_consent.dart';
import 'package:LingoMate/features/auth/welcome_screen.dart';
import 'package:LingoMate/features/phrase_management/phrase_history_screen.dart';
import 'package:LingoMate/features/settings/account_details.dart';
import 'package:LingoMate/features/settings/billing_screen.dart';
import 'package:LingoMate/features/settings/delete_account.dart';
import 'package:LingoMate/features/settings/help.dart';
import 'package:LingoMate/features/settings/main_language_tile.dart';
import 'package:LingoMate/features/settings/preferred_learning_language_tile.dart';
import 'package:LingoMate/features/settings/pronunciation_settings.dart';
import 'package:LingoMate/features/settings/recovery.dart';
import 'package:LingoMate/features/settings/notification_settings_screen.dart';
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
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
        listenable: themeController,
        builder: (context, _) {
          return ListView(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: Icon(Icons.credit_card, color: scheme.primary),
                    title: const Text('Billing', textAlign: TextAlign.center),
                    subtitle: const Text(
                      'Packages and AI credit balance',
                      textAlign: TextAlign.center,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const BillingScreen(),
                    )),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    key: const Key('settings_ad_privacy'),
                    leading: Icon(Icons.privacy_tip_outlined, color: scheme.primary),
                    title: const Text('Ad privacy choices',
                        textAlign: TextAlign.center),
                    subtitle: const Text(
                      'Review consent for ads on Translate and Games Hub',
                      textAlign: TextAlign.center,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await showAdPrivacyOptions();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Ad privacy choices apply on iOS and Android.',
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              _buildSectionHeader(context, 'Appearance'),
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: LinguliaTokens.spaceMd),
                child: Text(
                  'Theme family',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: LinguliaTokens.spaceSm),
              ...LinguliaThemeFamily.values.map((family) {
                return RadioListTile<LinguliaThemeFamily>(
                  value: family,
                  groupValue: themeController.family,
                  onChanged: (value) {
                    if (value != null) themeController.setFamily(value);
                  },
                  title: Text(family.label, textAlign: TextAlign.center),
                  subtitle: Text(family.subtitle, textAlign: TextAlign.center),
                  secondary: CircleAvatar(
                    backgroundColor: family == LinguliaThemeFamily.cosmic
                        ? LinguliaTokens.cosmicPrimary
                        : LinguliaTokens.auroraPrimary,
                    radius: 12,
                  ),
                );
              }),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  LinguliaTokens.spaceMd,
                  12,
                  LinguliaTokens.spaceMd,
                  0,
                ),
                child: Text(
                  'Brightness',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              RadioListTile<ThemeMode>(
                value: ThemeMode.system,
                groupValue: themeController.mode,
                onChanged: (value) {
                  if (value != null) themeController.setMode(value);
                },
                title: const Text('System', textAlign: TextAlign.center),
                subtitle: const Text(
                  'Follow device light/dark',
                  textAlign: TextAlign.center,
                ),
              ),
              RadioListTile<ThemeMode>(
                value: ThemeMode.light,
                groupValue: themeController.mode,
                onChanged: (value) {
                  if (value != null) themeController.setMode(value);
                },
                title: const Text('Light', textAlign: TextAlign.center),
              ),
              RadioListTile<ThemeMode>(
                value: ThemeMode.dark,
                groupValue: themeController.mode,
                onChanged: (value) {
                  if (value != null) themeController.setMode(value);
                },
                title: const Text('Dark', textAlign: TextAlign.center),
              ),
              const Divider(height: 32, thickness: 1),
              _buildSectionHeader(context, 'Account Management'),
              _buildSettingsTile(context, 'Account Details', Icons.person, () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AccountDetailsScreen(),
                  ),
                );
              }),
              _buildSettingsTile(context, 'Recovery', Icons.restore, () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => PasswordRecoveryPage(),
                  ),
                );
              }),
              const Divider(height: 32, thickness: 1),
              _buildSectionHeader(context, 'General Management'),
              const MainLanguageTile(),
              const PreferredLearningLanguageTile(),
              const PronunciationSettingsTile(),
              _buildSettingsTile(
                context,
                'Notification Settings',
                Icons.notifications,
                () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const NotificationSettingsScreen(),
                    ),
                  );
                },
              ),
              _buildSettingsTile(context, 'Help', Icons.help, () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => HelpSection()),
                );
              }),
              _buildSettingsTile(context, 'Delete Account', Icons.delete, () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => DeleteAccountPage()),
                );
              }),
              const Divider(height: 32, thickness: 1),
              _buildSectionHeader(context, 'History'),
              _buildSettingsTile(context, 'View All Phrases', Icons.history,
                  () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => PhraseHistoryScreen(),
                  ),
                );
              }),
              _buildSettingsTile(context, 'Log Off', Icons.exit_to_app,
                  () async {
                try {
                  await authService.signOut();
                  if (!context.mounted) return;
                  Navigator.of(context).pushNamedAndRemoveUntil(
                    WelcomeScreen.id,
                    (route) => false,
                  );
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Log off failed: $e')),
                  );
                }
              }),
              const SizedBox(height: LinguliaTokens.spaceXl),
              Center(
                child: Text(
                  'Lingulia',
                  style: TextStyle(
                    color: scheme.primary.withValues(alpha: 0.7),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: LinguliaTokens.spaceLg),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        LinguliaTokens.spaceMd,
        LinguliaTokens.spaceXl,
        LinguliaTokens.spaceMd,
        LinguliaTokens.spaceSm,
      ),
      child: Text(
        title,
        textAlign: TextAlign.center,
        style: Theme.of(context)
            .textTheme
            .titleLarge
            ?.copyWith(color: primary, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildSettingsTile(
    BuildContext context,
    String title,
    IconData icon,
    VoidCallback onTap,
  ) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title, textAlign: TextAlign.center),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
