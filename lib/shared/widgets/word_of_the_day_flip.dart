import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:LingoMate/features/phrase_management/collection_meaning.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/theme/app_theme.dart';

/// Opens the Word of the Day card, flips it to the translation, and closes on
/// a tap outside the card.
Future<void> showWordOfTheDayFlip(
  BuildContext context, {
  required VocabularyItem item,
  required String phrase,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close Word of the Day',
    barrierColor: Colors.black.withValues(alpha: 0.46),
    transitionDuration: const Duration(milliseconds: 560),
    pageBuilder: (context, animation, secondaryAnimation) {
      return CollectionMeaningScope(
        child: WordOfTheDayFlipOverlay(
          animation: animation,
          item: item,
          phrase: phrase,
        ),
      );
    },
  );
}

class WordOfTheDayFlipOverlay extends StatelessWidget {
  const WordOfTheDayFlipOverlay({
    super.key,
    required this.animation,
    required this.item,
    required this.phrase,
  });

  final Animation<double> animation;
  final VocabularyItem item;
  final String phrase;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            final t = Curves.easeInOutCubic.transform(animation.value);
            final scale = 0.88 + (0.16 * t);
            final angle = t * math.pi;
            final showBack = angle > math.pi / 2;
            return Transform.scale(
              scale: scale,
              child: Transform(
                key: const Key('word_of_the_day_flip'),
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateY(angle),
                child: showBack
                    ? Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()..rotateY(math.pi),
                        child: _FlipFace(
                          back: true,
                          child: CollectionMeaningText(
                            item,
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color:
                                      Theme.of(context).colorScheme.onSurface,
                                ),
                          ),
                        ),
                      )
                    : _FlipFace(
                        back: false,
                        child: Text(
                          phrase,
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FlipFace extends StatelessWidget {
  const _FlipFace({required this.back, required this.child});

  final bool back;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: Container(
        key: Key(back ? 'word_of_the_day_back' : 'word_of_the_day_front'),
        width: 300,
        constraints: const BoxConstraints(minHeight: 180),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
          boxShadow: LinguliaTokens.softShadow(
            dark: Theme.of(context).brightness == Brightness.dark,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              back ? 'Translation' : 'Word of the Day',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 16),
            DefaultTextStyle.merge(
              textAlign: TextAlign.center,
              child: back
                  ? KeyedSubtree(
                      key: const Key('word_of_the_day_translation'),
                      child: child,
                    )
                  : child,
            ),
          ],
        ),
      ),
    );
  }
}
