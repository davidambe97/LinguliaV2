import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:LingoMate/theme/app_theme.dart';

/// Makes the existing Home and sidebar branding a shortcut to the same guide.
class LinguliaHelpTrigger extends StatelessWidget {
  const LinguliaHelpTrigger({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(LinguliaTokens.radiusSm);
    return Tooltip(
      message: 'How to use Lingulia',
      child: Material(
        type: MaterialType.transparency,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: () => showLinguliaHelpCard(context),
          child: child,
        ),
      ),
    );
  }
}

Future<void> showLinguliaHelpCard(BuildContext context) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  final themes = InheritedTheme.capture(
    from: context,
    to: Navigator.of(context, rootNavigator: true).context,
  );
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    transitionDuration:
        reduceMotion ? Duration.zero : const Duration(milliseconds: 360),
    pageBuilder: (context, animation, secondaryAnimation) =>
        themes.wrap(const SafeArea(child: _LinguliaHelpCard())),
    transitionBuilder: (context, animation, _, child) {
      if (reduceMotion) return child;
      final turn = Curves.easeOutCubic.transform(animation.value);
      return Transform(
        key: const Key('lingulia_help_flip'),
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0012)
          ..rotateY((turn - 1) * math.pi / 2),
        child: child,
      );
    },
  );
}

class _LinguliaHelpCard extends StatelessWidget {
  const _LinguliaHelpCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dialog(
      key: const Key('lingulia_help_card'),
      backgroundColor: linguliaColorsOf(context).cardFill,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(LinguliaTokens.spaceMd),
      constraints: const BoxConstraints(maxWidth: 460),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LinguliaTokens.radiusLg),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(LinguliaTokens.spaceLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'How to use Lingulia',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: LinguliaTokens.spaceMd),
            const _HelpTip(
              icon: Icons.auto_awesome_outlined,
              title: 'Word of the Day',
              detail: 'Tap the card to flip it and see the translation.',
            ),
            const _HelpTip(
              icon: Icons.add_circle_outline,
              title: 'Quick add',
              detail: 'Swipe sideways through the My Dictionary filters. '
                  'Pick one before adding a phrase to save it to that collection.',
            ),
            const _HelpTip(
              icon: Icons.info_outline,
              title: 'Phrase status',
              detail: 'Press and hold the dot beside a saved phrase '
                  '(or hover over it) to see its review status.',
            ),
            const _HelpTip(
              icon: Icons.person_outline,
              title: 'Profile shortcuts',
              detail: 'Tap your avatar to change pronunciation, your main '
                  'language, or the Word of the Day collection.',
            ),
            const _HelpTip(
              icon: Icons.check_circle_outline,
              title: 'Daily Review',
              detail: 'Tap Daily Review on Home to open Remember '
                  'and review due words.',
            ),
            const SizedBox(height: LinguliaTokens.spaceXs),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Got it'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HelpTip extends StatelessWidget {
  const _HelpTip({
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: LinguliaTokens.spaceMd),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: LinguliaTokens.spaceSm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: LinguliaTokens.spaceXs),
                Text(
                  detail,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: linguliaColorsOf(context).mutedText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
