import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:LingoMate/engines/retention/default_retention_engine.dart';
import 'package:LingoMate/engines/retention/retention_engine.dart';
import 'package:LingoMate/features/shell/main_shell_scope.dart';
import 'package:LingoMate/features/shell/shell_feature.dart';
import 'package:LingoMate/shared/widgets/gradient_shell.dart';
import 'package:LingoMate/shared/widgets/lingulia_surface.dart';
import 'package:LingoMate/shared/widgets/random_phrase.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Redesign Home: brand header, Word of the Day, Daily Review, shortcut grid.
class HomeDashboard extends StatefulWidget {
  const HomeDashboard({super.key});

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  int? _dueCount;
  bool _loadingDue = true;

  @override
  void initState() {
    super.initState();
    _loadDue();
  }

  bool get _signedIn {
    try {
      return FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      // Unsigned widget tests / preview before Firebase.initializeApp.
      return false;
    }
  }

  Future<void> _loadDue() async {
    if (!_signedIn) {
      if (mounted) {
        setState(() {
          _dueCount = null;
          _loadingDue = false;
        });
      }
      return;
    }
    try {
      final RetentionEngine retention = DefaultRetentionEngine();
      final due = await retention.getDueVocabulary(
        config: const RetentionConfig(),
        applySessionLimit: false,
      );
      if (!mounted) return;
      setState(() {
        _dueCount = due.length;
        _loadingDue = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _dueCount = null;
        _loadingDue = false;
      });
    }
  }

  void _open(ShellFeature feature) {
    MainShellScope.of(context).openFeature(feature);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final crossAxisCount = width >= 900 ? 3 : 2;
    // Taller tiles on phones so subtitle + icon fit without RenderFlex overflow.
    final childAspect = width >= 900 ? 1.35 : (width >= 600 ? 1.15 : 0.92);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GradientShell(
        child: SafeArea(
          bottom: false,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    LinguliaTokens.spaceLg,
                    LinguliaTokens.spaceMd,
                    LinguliaTokens.spaceLg,
                    LinguliaTokens.spaceSm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              gradient: LinguliaTokens.brandGradient,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.language,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: LinguliaTokens.spaceMd),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Lingulia',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: scheme.onSurface,
                                      ),
                                ),
                                Text(
                                  'Memorising Made Simple',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(color: colors.mutedText),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Settings',
                            onPressed: () => _open(ShellFeature.settings),
                            icon: const Icon(Icons.settings_outlined),
                          ),
                        ],
                      ),
                      const SizedBox(height: LinguliaTokens.spaceLg),
                      Text(
                        'Word of the Day',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: LinguliaTokens.spaceSm),
                      const WordOfTheDayCard(),
                      const SizedBox(height: LinguliaTokens.spaceLg),
                      LinguliaSurface(
                        onTap: () => _open(ShellFeature.remember),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            scheme.primary,
                            LinguliaTokens.brandSecondary,
                          ],
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.psychology_alt_rounded,
                              color: Colors.white,
                              size: 36,
                            ),
                            const SizedBox(width: LinguliaTokens.spaceMd),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Daily Review',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _loadingDue
                                        ? 'Checking due words…'
                                        : _dueCount == null
                                            ? 'Open Remember to review your phrases.'
                                            : _dueCount == 0
                                                ? 'Nothing due right now — keep exploring.'
                                                : '$_dueCount word${_dueCount == 1 ? '' : 's'} due for review.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: Colors.white.withValues(
                                            alpha: 0.9,
                                          ),
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right,
                              color: Colors.white,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: LinguliaTokens.spaceLg),
                      Text(
                        'Shortcuts',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: LinguliaTokens.spaceSm),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: LinguliaTokens.spaceLg,
                ),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    mainAxisSpacing: LinguliaTokens.spaceMd,
                    crossAxisSpacing: LinguliaTokens.spaceMd,
                    childAspectRatio: childAspect,
                  ),
                  delegate: SliverChildListDelegate([
                    ShortcutTile(
                      key: const Key('shortcut_dictionary'),
                      icon: Icons.menu_book_rounded,
                      label: 'Dictionary',
                      subtitle: 'Browse your phrases',
                      onTap: () => _open(ShellFeature.dictionary),
                    ),
                    ShortcutTile(
                      key: const Key('shortcut_collections'),
                      icon: Icons.folder_special_outlined,
                      label: 'Collections',
                      subtitle: 'Language lists',
                      onTap: () => _open(ShellFeature.collections),
                      color: LinguliaTokens.brandSecondary,
                    ),
                    ShortcutTile(
                      key: const Key('shortcut_remember'),
                      icon: Icons.psychology_outlined,
                      label: 'Remember',
                      subtitle: 'Spaced review',
                      onTap: () => _open(ShellFeature.remember),
                      color: LinguliaTokens.brandAccent,
                    ),
                    ShortcutTile(
                      key: const Key('shortcut_games'),
                      icon: Icons.sports_esports_outlined,
                      label: 'Games Hub',
                      subtitle: 'Hangman & Sudoku',
                      onTap: () => _open(ShellFeature.gamesHub),
                      color: LinguliaTokens.brandSecondary,
                    ),
                    ShortcutTile(
                      key: const Key('shortcut_ai'),
                      icon: Icons.auto_awesome,
                      label: 'AI Practice',
                      subtitle: 'Linked sentences',
                      onTap: () => _open(ShellFeature.aiPractice),
                      color: LinguliaTokens.brandAccent,
                    ),
                    ShortcutTile(
                      key: const Key('shortcut_progress'),
                      icon: Icons.insights_outlined,
                      label: 'Progress',
                      subtitle: 'Mastery overview',
                      onTap: () => _open(ShellFeature.progress),
                      color: LinguliaTokens.brandSuccess,
                    ),
                  ]),
                ),
              ),
              const SliverToBoxAdapter(
                child: SizedBox(height: LinguliaTokens.spaceXl),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Styled Word of the Day card reusing [RandomPhraseWidget] data source.
class WordOfTheDayCard extends StatelessWidget {
  const WordOfTheDayCard({super.key});

  @override
  Widget build(BuildContext context) {
    return LinguliaSurface(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: LinguliaTokens.spaceMd,
                vertical: LinguliaTokens.spaceSm,
              ),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    LinguliaTokens.brandPrimary,
                    LinguliaTokens.brandAccent,
                  ],
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.wb_sunny_outlined, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Today’s pick from your phrases',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            RandomPhraseWidget(compact: true),
          ],
        ),
      ),
    );
  }
}
