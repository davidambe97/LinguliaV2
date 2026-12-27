import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/core/auth/auth_service.dart';
import 'package:LingoMate/features/ads/ad_consent.dart';
import 'package:LingoMate/features/auth/welcome_screen.dart';
import 'package:LingoMate/features/settings/account_details.dart';
import 'package:LingoMate/features/settings/billing_screen.dart';
import 'package:LingoMate/features/settings/delete_account.dart';
import 'package:LingoMate/features/settings/recovery.dart';
import 'package:LingoMate/features/settings/settings_chrome.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/theme/app_theme.dart';

class AccountPrivacyScreen extends StatelessWidget {
  const AccountPrivacyScreen({super.key});

  Future<void> _signOut(BuildContext context) async {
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
        SnackBar(content: Text('Sign out failed: $e')),
      );
    }
  }

  Future<void> _openAdPrivacy(BuildContext context) async {
    await showAdPrivacyOptions();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Ad privacy choices apply on iOS and Android.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const BackOrLearnHomeLeading(backTooltip: 'Back'),
        centerTitle: true,
        title: const Text('Account & privacy'),
      ),
      body: SettingsPageBody(
        children: [
          const AccountProfileHeader(),
          const SettingsSectionHeader('Account'),
          SettingsGroupCard(
            children: [
              SettingsNavRow(
                key: const Key('account_details_row'),
                icon: Icons.badge_outlined,
                label: 'Account details',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AccountDetailsScreen(),
                  ),
                ),
              ),
              SettingsNavRow(
                key: const Key('account_recovery_row'),
                icon: Icons.restore,
                label: 'Account recovery',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PasswordRecoveryPage(),
                  ),
                ),
              ),
              SettingsNavRow(
                key: const Key('account_billing_row'),
                icon: Icons.credit_card,
                label: 'Billing & AI credits',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const BillingScreen(),
                  ),
                ),
              ),
            ],
          ),
          const SettingsSectionHeader('Privacy'),
          SettingsGroupCard(
            children: [
              SettingsNavRow(
                key: const Key('settings_ad_privacy'),
                icon: Icons.privacy_tip_outlined,
                label: 'Ad privacy choices',
                subtitle: 'Manage consent for Translate and Games Hub.',
                onTap: () => _openAdPrivacy(context),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SettingsGroupCard(
            children: [
              SettingsNavRow(
                key: const Key('account_sign_out'),
                icon: Icons.logout,
                label: 'Sign out',
                onTap: () => _signOut(context),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SettingsGroupCard(
            children: [
              SettingsNavRow(
                key: const Key('account_delete'),
                icon: Icons.delete_outline,
                label: 'Delete account',
                destructive: true,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => DeleteAccountPage(),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String accountInitials(String name) {
  final parts =
      name.split(RegExp(r'\s+')).where((part) => part.isNotEmpty).toList();
  if (parts.isEmpty) return 'L';
  if (parts.length == 1) {
    return parts.first.substring(0, 1).toUpperCase();
  }
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
      .toUpperCase();
}

/// Profile header that matches the mockup: initials avatar, name, chevron.
class AccountProfileHeader extends StatelessWidget {
  const AccountProfileHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final user =
        Firebase.apps.isEmpty ? null : FirebaseAuth.instance.currentUser;
    final name = (user?.displayName?.trim().isNotEmpty ?? false)
        ? user!.displayName!.trim()
        : (user?.email ?? 'Not signed in');
    final colors = linguliaColorsOf(context);
    final scheme = Theme.of(context).colorScheme;

    return SettingsGroupCard(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            key: const Key('account_profile_header'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => AccountDetailsScreen()),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: scheme.primary.withValues(alpha: 0.14),
                    backgroundImage: user?.photoURL != null
                        ? NetworkImage(user!.photoURL!)
                        : null,
                    child: user?.photoURL == null
                        ? Text(
                            accountInitials(name),
                            style: TextStyle(
                              color: scheme.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                        if (user?.email != null)
                          Text(
                            user!.email!,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: colors.mutedText),
                          ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: colors.mutedText),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
