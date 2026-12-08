import 'package:flutter/material.dart';
import 'package:water_drop_nav_bar/water_drop_nav_bar.dart';

import 'package:LingoMate/core/auth/auth_service.dart';
import 'package:LingoMate/features/auth/welcome_screen.dart';
import 'package:LingoMate/features/phrase_management/phrase_history_screen.dart';
import 'package:LingoMate/features/settings/account_details.dart';
import 'package:LingoMate/features/settings/delete_account.dart';
import 'package:LingoMate/features/settings/help.dart';
import 'package:LingoMate/features/settings/recovery.dart';
import 'package:LingoMate/features/settings/notification_settings_screen.dart';
import 'package:LingoMate/features/home/home_screen.dart';
import 'package:LingoMate/features/phrase_management/phrase_management_screen.dart';

class AppSettings extends StatefulWidget {
  static const id = 'AppSettings';

  @override
  State<AppSettings> createState() => _AppSettingsState();
}

class _AppSettingsState extends State<AppSettings> {
  int _selectedIndex = 2;

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    switch (index) {
      case 0:
        Navigator.pushReplacementNamed(context, PhraseManagementScreen.id);
        break;
      case 1:
        Navigator.pushReplacementNamed(context, HomeScreen.id);
        break;
      case 2:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(
          'Settings',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: Colors.indigoAccent,
      ),
      bottomNavigationBar: WaterDropNavBar(
        backgroundColor: Colors.white,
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
      body: ListView(
        children: [
          _buildSectionHeader(context, 'Account Management'),
          _buildSettingsTile(context, 'Account Details', Icons.person, () {
            Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => AccountDetailsScreen()));
          }),
          _buildSettingsTile(context, 'Recovery', Icons.restore, () {
            Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => PasswordRecoveryPage()));
          }),
          Divider(height: 32, thickness: 1),
          _buildSectionHeader(context, 'General Management'),
          _buildSettingsTile(
              context,
              'Notification Settings',
              Icons.notifications,
                  () async {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => NotificationSettingsScreen()),
                );
              }
          ),
          _buildSettingsTile(context, 'Help', Icons.help, () {
            Navigator.push(context,
                MaterialPageRoute(builder: (context) => HelpSection()));
          }),
          _buildSettingsTile(context, 'Delete Account', Icons.delete, () {
            Navigator.push(context,
                MaterialPageRoute(builder: (context) => DeleteAccountPage()));
          }),
          Divider(height: 32, thickness: 1),
          _buildSectionHeader(context, 'History'),
          _buildSettingsTile(context, 'View All Phrases', Icons.history, () {
            Navigator.push(context,
                MaterialPageRoute(builder: (context) => PhraseHistoryScreen()));
          }),
          _buildSettingsTile(context, 'Log Off', Icons.exit_to_app, () async {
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
        ],
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 32, 16, 8),
      child: Text(
        title,
        style: Theme.of(context)
            .textTheme
            .titleLarge
            ?.copyWith(color: Colors.teal),
      ),
    );
  }

  Widget _buildSettingsTile(
      BuildContext context, String title, IconData icon, void Function()? onTap) {
    return ListTile(
      leading: Icon(icon, color: Colors.teal),
      title: Text(title),
      trailing: Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
