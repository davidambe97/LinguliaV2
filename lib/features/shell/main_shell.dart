import 'package:flutter/material.dart';

import 'package:LingoMate/features/home/home_screen.dart';
import 'package:LingoMate/features/shell/games_hub_placeholder.dart';
import 'package:LingoMate/features/shell/main_shell_scope.dart';
import 'package:LingoMate/features/shell/retention_placeholder.dart';
import 'package:LingoMate/features/settings/app_settings.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Authenticated root: Learn · Play · Remember (Phase 3 chrome).
class MainShell extends StatefulWidget {
  static const String id = 'MainShell';

  const MainShell({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, 2);
  }

  void _selectTab(int i) {
    setState(() => _index = i.clamp(0, 2));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final wide = MediaQuery.sizeOf(context).width >= 900;

    final destinations = const [
      NavigationDestination(
        icon: Icon(Icons.menu_book_outlined),
        selectedIcon: Icon(Icons.menu_book),
        label: 'Learn',
      ),
      NavigationDestination(
        icon: Icon(Icons.sports_esports_outlined),
        selectedIcon: Icon(Icons.sports_esports),
        label: 'Play',
      ),
      NavigationDestination(
        icon: Icon(Icons.psychology_outlined),
        selectedIcon: Icon(Icons.psychology),
        label: 'Remember',
      ),
    ];

    final pages = [
      HomeScreen(embeddedInShell: true),
      const GamesHubPlaceholder(),
      const RetentionPlaceholder(),
    ];

    final shellBody = wide
        ? Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: _selectTab,
                  labelType: NavigationRailLabelType.all,
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: LinguliaTokens.spaceMd,
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.language, color: scheme.primary, size: 28),
                        const SizedBox(height: 4),
                        Text(
                          'Lingulia',
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    color: scheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                      ],
                    ),
                  ),
                  trailing: Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: IconButton(
                        tooltip: 'Settings',
                        icon: const Icon(Icons.settings_outlined),
                        onPressed: () {
                          Navigator.of(context).pushNamed(AppSettings.id);
                        },
                      ),
                    ),
                  ),
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.menu_book_outlined),
                      selectedIcon: Icon(Icons.menu_book),
                      label: Text('Learn'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.sports_esports_outlined),
                      selectedIcon: Icon(Icons.sports_esports),
                      label: Text('Play'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.psychology_outlined),
                      selectedIcon: Icon(Icons.psychology),
                      label: Text('Remember'),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: IndexedStack(index: _index, children: pages)),
              ],
            ),
          )
        : Scaffold(
            body: IndexedStack(index: _index, children: pages),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _selectTab,
              destinations: destinations,
            ),
          );

    return MainShellScope(
      currentIndex: _index,
      selectTab: _selectTab,
      child: shellBody,
    );
  }
}
