import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:LingoMate/theme/app_theme.dart';
import 'package:LingoMate/theme/theme_controller.dart';
import 'package:water_drop_nav_bar/water_drop_nav_bar.dart';

import '../PhraseManagement/PhraseHistoryScreen.dart';
import '../Services/homeNotification.dart';
import '../Settings/AccountDetails.dart';
import '../Settings/deleteAccount.dart';
import '../Settings/help.dart';
import '../Settings/recovery.dart';
import '../Settings/screenSettings.dart';
import 'Home.dart';
import 'PhraseManagement.dart';

class AppSettings extends StatefulWidget {
  static const id = 'AppSettings';

  const AppSettings({super.key, this.firebaseInitialized = true});

  final bool firebaseInitialized;

  @override
  State<AppSettings> createState() => _AppSettingsState();
}

class _AppSettingsState extends State<AppSettings> {
  int _selectedIndex = 2;

  bool get _signedIn =>
      widget.firebaseInitialized && FirebaseAuth.instance.currentUser != null;

  void _requireSignIn() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Sign in to use this section.'),
        duration: Duration(seconds: 3),
      ),
    );
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    switch (index) {
      case 0:
        if (!_signedIn) {
          _requireSignIn();
          return;
        }
        Navigator.pushReplacementNamed(context, PhraseManagementScreen.id);
        break;
      case 1:
        if (!_signedIn) {
          _requireSignIn();
          return;
        }
        Navigator.pushReplacementNamed(context, HomeScreen.id);
        break;
      case 2:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      bottomNavigationBar: WaterDropNavBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        waterDropColor: scheme.primary,
        onItemSelected: _onItemTapped,
        selectedIndex: _selectedIndex,
        barItems: [
          BarItem(
            filledIcon: Icons.add_circle,
            outlinedIcon: Icons.add_circle_outline_rounded,
          ),
          BarItem(
            filledIcon: Icons.home,
            outlinedIcon: Icons.home_outlined,
          ),
          BarItem(
            filledIcon: Icons.menu_open_sharp,
            outlinedIcon: Icons.menu,
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: themeController,
        builder: (context, _) {
          return ListView(
            children: [
              _buildSectionHeader(context, 'Appearance'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Theme family',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 8),
              ...LinguliaThemeFamily.values.map((family) {
                return RadioListTile<LinguliaThemeFamily>(
                  value: family,
                  groupValue: themeController.family,
                  onChanged: (value) {
                    if (value != null) themeController.setFamily(value);
                  },
                  title: Text(family.label),
                  subtitle: Text(family.subtitle),
                  secondary: CircleAvatar(
                    backgroundColor: family == LinguliaThemeFamily.cosmic
                        ? const Color(0xFFB026FF)
                        : const Color(0xFF7C4DFF),
                    radius: 12,
                  ),
                );
              }),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Text(
                  'Brightness',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              RadioListTile<ThemeMode>(
                value: ThemeMode.system,
                groupValue: themeController.mode,
                onChanged: (value) {
                  if (value != null) themeController.setMode(value);
                },
                title: const Text('System'),
                subtitle: const Text('Follow device light/dark'),
              ),
              RadioListTile<ThemeMode>(
                value: ThemeMode.light,
                groupValue: themeController.mode,
                onChanged: (value) {
                  if (value != null) themeController.setMode(value);
                },
                title: const Text('Light'),
              ),
              RadioListTile<ThemeMode>(
                value: ThemeMode.dark,
                groupValue: themeController.mode,
                onChanged: (value) {
                  if (value != null) themeController.setMode(value);
                },
                title: const Text('Dark'),
              ),
              const Divider(height: 32, thickness: 1),
              _buildSectionHeader(context, 'Account Management'),
              _buildSettingsTile(context, 'Account Details', Icons.person, () {
                if (!_signedIn) {
                  _requireSignIn();
                  return;
                }
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => AccountDetailsScreen()));
              }),
              _buildSettingsTile(context, 'Recovery', Icons.restore, () {
                if (!widget.firebaseInitialized) {
                  _requireSignIn();
                  return;
                }
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => PasswordRecoveryPage()));
              }),
              const Divider(height: 32, thickness: 1),
              _buildSectionHeader(context, 'General Management'),
              _buildSettingsTile(
                  context, 'Notification Settings', Icons.notifications, () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const NotificationSettingsScreen()),
                );
              }),
              _buildSettingsTile(context, 'Help', Icons.help, () {
                Navigator.push(context,
                    MaterialPageRoute(builder: (context) => HelpSection()));
              }),
              _buildSettingsTile(context, 'Delete Account', Icons.delete, () {
                if (!_signedIn) {
                  _requireSignIn();
                  return;
                }
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => DeleteAccountPage()));
              }),
              const Divider(height: 32, thickness: 1),
              _buildSectionHeader(context, 'History'),
              _buildSettingsTile(context, 'View All Phrases', Icons.history,
                  () {
                if (!_signedIn) {
                  _requireSignIn();
                  return;
                }
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => PhraseHistoryScreen()));
              }),
              _buildSettingsTile(context, 'Log Off', Icons.exit_to_app, () {}),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 32, 16, 8),
      child: Text(
        title,
        style: Theme.of(context)
            .textTheme
            .titleLarge
            ?.copyWith(color: primary, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildSettingsTile(
      BuildContext context, String title, IconData icon, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
