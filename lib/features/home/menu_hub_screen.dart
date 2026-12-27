import 'package:flutter/material.dart';

import 'package:LingoMate/features/settings/billing_screen.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/features/shell/main_shell_scope.dart';
import 'package:LingoMate/features/shell/shell_feature.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/shared/widgets/lingulia_surface.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Menu tab — hub list into existing features (keeps shell navbar).
class MenuHubScreen extends StatelessWidget {
  const MenuHubScreen({super.key});

  static const _items = <_MenuItem>[
    _MenuItem(
      feature: ShellFeature.dictionary,
      icon: Icons.menu_book_rounded,
      subtitle: 'All saved phrases with language filters',
    ),
    _MenuItem(
      feature: ShellFeature.collections,
      icon: Icons.folder_special_outlined,
      subtitle: 'Your language collections',
    ),
    _MenuItem(
      feature: ShellFeature.remember,
      icon: Icons.psychology_outlined,
      subtitle: 'Retention & daily review',
    ),
    _MenuItem(
      feature: ShellFeature.gamesHub,
      icon: Icons.sports_esports_outlined,
      subtitle: 'Hangman and Word Sudoku',
    ),
    _MenuItem(
      feature: ShellFeature.aiPractice,
      icon: Icons.auto_awesome,
      subtitle: 'Contextual vocabulary practice',
    ),
    _MenuItem(
      feature: ShellFeature.progress,
      icon: Icons.insights_outlined,
      subtitle: 'Mastery ladder overview',
    ),
    _MenuItem(
      feature: ShellFeature.settings,
      icon: Icons.settings_outlined,
      subtitle: 'Appearance, account, notifications',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = linguliaColorsOf(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        leading: const LearnHomeButton(),
        title: const Text('Menu'),
      ),
      body: GradientShell(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
            children: [
              Text(
                'Jump into any Lingulia feature',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.mutedText,
                    ),
              ),
              const SizedBox(height: LinguliaTokens.spaceLg),
              for (final item in _items)
                _menuCard(
                  context,
                  title: item.feature.label,
                  subtitle: item.subtitle,
                  icon: item.icon,
                  onTap: () =>
                      MainShellScope.of(context).openFeature(item.feature),
                ),
              _menuCard(
                context,
                title: 'Billing',
                subtitle: 'Packages and AI credit balance',
                icon: Icons.receipt_long_outlined,
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const BillingScreen(),
                )),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menuCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: LinguliaTokens.spaceMd),
      child: LinguliaSurface(
        padding: EdgeInsets.zero,
        darkOutline: true,
        onTap: onTap,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: LinguliaTokens.spaceMd,
            vertical: LinguliaTokens.spaceSm,
          ),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(LinguliaTokens.radiusSm),
            ),
            child: Icon(icon, color: primary),
          ),
          title:
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(subtitle),
          trailing: Icon(Icons.chevron_right,
              color: linguliaColorsOf(context).mutedText),
        ),
      ),
    );
  }
}

class _MenuItem {
  const _MenuItem({
    required this.feature,
    required this.icon,
    required this.subtitle,
  });

  final ShellFeature feature;
  final IconData icon;
  final String subtitle;
}
