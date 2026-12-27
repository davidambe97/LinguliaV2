import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:LingoMate/features/phrase_management/collection_meaning.dart';
import 'package:LingoMate/shared/models/vocabulary_item.dart';
import 'package:LingoMate/shared/widgets/lingulia_surface.dart';
import 'package:LingoMate/theme/app_theme.dart';

WordOfTheDayFlipOverlayState? _openFlip;

/// The Home Word of the Day card face, used both in place and while it flips.
class WordOfTheDayCardFace extends StatelessWidget {
  const WordOfTheDayCardFace({
    super.key,
    required this.phrase,
    this.item,
    this.back = false,
    this.trailing,
  });

  final String phrase;
  final VocabularyItem? item;
  final bool back;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LinguliaSurface(
      padding: EdgeInsets.zero,
      darkOutline: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
                  const Icon(Icons.auto_awesome, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Word of the Day',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  if (Theme.of(context).brightness == Brightness.dark) ...[
                    const SizedBox(width: 8),
                    Text(
                      back ? 'Tap for original' : 'Tap for translation',
                      key: const Key('word_of_the_day_hint'),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.62),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                LinguliaTokens.spaceMd,
                LinguliaTokens.spaceMd,
                LinguliaTokens.spaceSm,
                LinguliaTokens.spaceMd,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: trailing == null ? 8 : 48,
                    ),
                    child: back
                        ? KeyedSubtree(
                            key: const Key('word_of_the_day_translation'),
                            child: item == null
                                ? const SizedBox.shrink()
                                : CollectionMeaningText(
                                    item!,
                                    style: TextStyle(
                                      fontSize: 26,
                                      color: scheme.onSurface,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                          )
                        : Text(
                            phrase,
                            key: const Key('word_of_the_day_phrase'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 26,
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                  ),
                  if (trailing != null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: trailing,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lifts the Word of the Day card, flips it to the translation, and reverses
/// that motion when the area around the card is tapped.
Future<void> showWordOfTheDayFlip(
  BuildContext context, {
  required Rect origin,
  required VocabularyItem item,
  required String phrase,
}) {
  if (_openFlip != null) return Future.value();
  final overlay = Overlay.of(context, rootOverlay: true);
  final closed = Completer<void>();
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (overlayContext) {
      return CollectionMeaningScope(
        child: WordOfTheDayFlipOverlay(
          origin: origin,
          item: item,
          phrase: phrase,
          onClosed: () {
            entry.remove();
            if (!closed.isCompleted) closed.complete();
          },
        ),
      );
    },
  );
  overlay.insert(entry);
  return closed.future;
}

Future<void> closeWordOfTheDayFlip() async {
  await _openFlip?.close();
}

class WordOfTheDayFlipOverlay extends StatefulWidget {
  const WordOfTheDayFlipOverlay({
    super.key,
    required this.origin,
    required this.item,
    required this.phrase,
    required this.onClosed,
  });

  final Rect origin;
  final VocabularyItem item;
  final String phrase;
  final VoidCallback onClosed;

  @override
  State<WordOfTheDayFlipOverlay> createState() =>
      WordOfTheDayFlipOverlayState();
}

class WordOfTheDayFlipOverlayState extends State<WordOfTheDayFlipOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _openFlip = this;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    )..forward();
  }

  Future<void> close() async {
    if (_closing || !mounted) return;
    _closing = true;
    await _controller.reverse();
    if (!mounted) return;
    if (_openFlip == this) _openFlip = null;
    widget.onClosed();
  }

  @override
  void dispose() {
    if (_openFlip == this) _openFlip = null;
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final destWidth = math.min(widget.origin.width * 1.08, screen.width - 32);
    final dest = Rect.fromCenter(
      center: Offset(screen.width / 2, screen.height / 2),
      width: destWidth,
      height: widget.origin.height,
    );

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final come = Curves.easeOutCubic.transform((t / 0.42).clamp(0.0, 1.0));
        final flip = Curves.easeInOutCubic
            .transform(((t - 0.38) / 0.62).clamp(0.0, 1.0));
        final rect = Rect.lerp(widget.origin, dest, come)!;
        final angle = flip * math.pi;
        final showBack = angle > math.pi / 2;
        return Material(
          color: Colors.transparent,
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  key: const Key('word_of_the_day_flip_barrier'),
                  behavior: HitTestBehavior.opaque,
                  onTap: close,
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: 0.46 * come),
                  ),
                ),
              ),
              Positioned(
                left: rect.left,
                top: rect.top,
                width: rect.width,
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
                          child: WordOfTheDayCardFace(
                            key: const Key('word_of_the_day_back'),
                            phrase: widget.phrase,
                            item: widget.item,
                            back: true,
                          ),
                        )
                      : WordOfTheDayCardFace(
                          key: const Key('word_of_the_day_front'),
                          phrase: widget.phrase,
                          item: widget.item,
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
