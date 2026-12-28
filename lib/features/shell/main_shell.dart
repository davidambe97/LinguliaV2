import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/core/auth/auth_service.dart';
import 'package:LingoMate/features/ai_practice/ai_practice_home.dart';
import 'package:LingoMate/features/home/collections_screen.dart';
import 'package:LingoMate/features/home/dictionary_screen.dart';
import 'package:LingoMate/features/home/home_dashboard.dart';
import 'package:LingoMate/features/home/lingulia_help_card.dart';
import 'package:LingoMate/features/home/menu_hub_screen.dart';
import 'package:LingoMate/features/home/progress_screen.dart';
import 'package:LingoMate/features/phrase_management/phrase_management_screen.dart';
import 'package:LingoMate/features/settings/app_settings.dart';
import 'package:LingoMate/features/shell/games_hub_placeholder.dart'
    show GamesHubPlaceholder;
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/features/shell/main_shell_scope.dart';
import 'package:LingoMate/features/shell/retention_placeholder.dart';
import 'package:LingoMate/features/shell/shell_feature.dart';
import 'package:LingoMate/features/shell/wave_bottom_nav.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/shared/widgets/lingulia_chrome.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Authenticated root: Add · Home · Menu with optional in-shell features.
class MainShell extends StatefulWidget {
  static const String id = 'MainShell';

  const MainShell({
    super.key,
    this.initialIndex = kLearnHomeTabIndex,
    this.initialFeature,
  });

  /// 0 Add · 1 Home · 2 Menu
  final int initialIndex;

  /// Optional feature page shown above the selected tab (keeps navbar).
  final ShellFeature? initialFeature;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _index;
  ShellFeature? _feature;
  String? _dictionaryCollection;
  bool _checkedSignupHelp = false;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, 2);
    _feature = widget.initialFeature;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.isCurrentOf(context) == true && !_checkedSignupHelp) {
      _checkedSignupHelp = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_maybeShowSignupHelp());
      });
    }
  }

  Future<void> _maybeShowSignupHelp() async {
    if (!mounted || Firebase.apps.isEmpty) return;
    try {
      final uid = authService.currentUser?.uid;
      if (uid == null || !await authService.hasPendingSignupHelp(uid)) return;
      if (!mounted || authService.currentUser?.uid != uid) return;
      if (ModalRoute.isCurrentOf(context) != true) {
        // A covering route appeared during the read; retry when the shell
        // becomes current instead of showing the guide over another screen.
        _checkedSignupHelp = false;
        return;
      }

      unawaited(showLinguliaHelpCard(context));
      // Record presentation without waiting for the user to dismiss it.
      await authService.markSignupHelpSeen(uid);
    } catch (e) {
      debugPrint('MainShell: could not present signup help: $e');
    }
  }

  void _selectTab(int i) {
    setState(() {
      _index = i.clamp(0, 2);
      _feature = null;
      _dictionaryCollection = null;
    });
  }

  void _openFeature(ShellFeature feature) {
    setState(() {
      _feature = feature;
      _dictionaryCollection = null;
    });
  }

  void _openDictionaryCollection(String code) {
    setState(() {
      _feature = ShellFeature.dictionary;
      _dictionaryCollection = code;
    });
  }

  void _clearFeature() {
    setState(() {
      _feature = null;
      _dictionaryCollection = null;
    });
  }

  Widget _featurePage(ShellFeature feature) {
    switch (feature) {
      case ShellFeature.dictionary:
        return DictionaryScreen(initialCollection: _dictionaryCollection);
      case ShellFeature.collections:
        return const CollectionsScreen();
      case ShellFeature.remember:
        return const RetentionPlaceholder();
      case ShellFeature.gamesHub:
        return const GamesHubPlaceholder();
      case ShellFeature.aiPractice:
        return const AiPracticeHome(embedded: true);
      case ShellFeature.progress:
        return const ProgressScreen();
      case ShellFeature.settings:
        return const AppSettings(embeddedInShell: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final wide = MediaQuery.sizeOf(context).width >= 900;

    // Build only the active tab/feature so unsigned previews and widget tests
    // do not construct Firebase-backed engines for offscreen destinations.
    final Widget body;
    if (_feature != null) {
      body = KeyedSubtree(
        key: ValueKey((_feature, _dictionaryCollection)),
        child: _featurePage(_feature!),
      );
    } else {
      switch (_index) {
        case 0:
          body = const PhraseManagementScreen(embeddedInShell: true);
        case 2:
          body = const MenuHubScreen();
        case 1:
        default:
          body = const HomeDashboard();
      }
    }

    final shellBody = wide
        ? Scaffold(
            body: Row(
              children: [
                _DesktopSidebar(
                  selectedIndex: _index,
                  activeFeature: _feature,
                  onSelectTab: _selectTab,
                  onOpenFeature: _openFeature,
                  primary: scheme.primary,
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ],
            ),
          )
        : GradientShell(
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: body,
              bottomNavigationBar: WaveBottomNav(
                selectedIndex: _index,
                onDestinationSelected: _selectTab,
              ),
            ),
          );

    return MainShellScope(
      currentIndex: _index,
      selectTab: _selectTab,
      openFeature: _openFeature,
      onOpenDictionaryCollection: _openDictionaryCollection,
      clearFeature: _clearFeature,
      activeFeature: _feature,
      child: LinguliaDismissFocus(child: shellBody),
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.selectedIndex,
    required this.activeFeature,
    required this.onSelectTab,
    required this.onOpenFeature,
    required this.primary,
  });

  final int selectedIndex;
  final ShellFeature? activeFeature;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<ShellFeature> onOpenFeature;
  final Color primary;

  @override
  Widget build(BuildContext context) {
    final colors = linguliaColorsOf(context);

    Widget navTile({
      required IconData icon,
      required String label,
      required bool selected,
      required VoidCallback onTap,
    }) {
      return ListTile(
        selected: selected,
        selectedTileColor: primary.withValues(alpha: 0.12),
        leading: Icon(icon, color: selected ? primary : colors.mutedText),
        title: _SidebarNavLabel(
          label: label,
          selected: selected,
          primary: primary,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LinguliaTokens.radiusSm),
        ),
        onTap: onTap,
      );
    }

    return SizedBox(
      width: 248,
      child: Material(
        color: colors.cardFill,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(LinguliaTokens.spaceMd),
            child: ListView(
              children: [
                LinguliaHelpTrigger(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: LinguliaTokens.spaceMd,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            gradient: LinguliaTokens.brandGradient,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.language,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Lingulia',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    color: primary,
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ),
                navTile(
                  icon: Icons.add_circle_outline,
                  label: 'Add',
                  selected: activeFeature == null && selectedIndex == 0,
                  onTap: () => onSelectTab(0),
                ),
                navTile(
                  icon: Icons.home_outlined,
                  label: 'Home',
                  selected: activeFeature == null && selectedIndex == 1,
                  onTap: () => onSelectTab(1),
                ),
                navTile(
                  icon: Icons.menu_rounded,
                  label: 'Menu',
                  selected: activeFeature == null && selectedIndex == 2,
                  onTap: () => onSelectTab(2),
                ),
                const Divider(height: LinguliaTokens.spaceLg),
                Text(
                  'Features',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: colors.mutedText,
                      ),
                ),
                const SizedBox(height: LinguliaTokens.spaceSm),
                for (final feature in ShellFeature.values)
                  navTile(
                    icon: _iconFor(feature),
                    label: feature.label,
                    selected: activeFeature == feature,
                    onTap: () => onOpenFeature(feature),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _iconFor(ShellFeature feature) {
    switch (feature) {
      case ShellFeature.dictionary:
        return Icons.menu_book_rounded;
      case ShellFeature.collections:
        return Icons.folder_special_outlined;
      case ShellFeature.remember:
        return Icons.psychology_outlined;
      case ShellFeature.gamesHub:
        return Icons.sports_esports_outlined;
      case ShellFeature.aiPractice:
        return Icons.auto_awesome;
      case ShellFeature.progress:
        return Icons.insights_outlined;
      case ShellFeature.settings:
        return Icons.settings_outlined;
    }
  }
}

class _SidebarNavLabel extends StatelessWidget {
  const _SidebarNavLabel({
    required this.label,
    required this.selected,
    required this.primary,
  });

  final String label;
  final bool selected;
  final Color primary;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? primary : null,
      ),
    );
  }
}
