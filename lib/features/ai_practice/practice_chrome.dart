import 'package:flutter/material.dart';

import 'package:LingoMate/theme/app_theme.dart';

const practicePadding = 20.0;
const _radius = BorderRadius.all(Radius.circular(20));
const _purple = Color(0xFF5931C4);
const _gradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [LinguliaTokens.brandPrimary, _purple],
);

Color practiceInk(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFFD8C6FF)
        : _purple;

Color practiceMuted(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFFBDB0D1)
        : const Color(0xFF635773);

class PracticeDivider extends StatelessWidget {
  const PracticeDivider({super.key});

  @override
  Widget build(BuildContext context) => Divider(
        height: 1,
        indent: 14,
        endIndent: 14,
        color: practiceMuted(context).withValues(alpha: 0.22),
      );
}

AppBar practiceAppBar(
  BuildContext context,
  String title, {
  Widget? leading,
  List<Widget>? actions,
}) {
  final theme = Theme.of(context);
  final dark = theme.brightness == Brightness.dark;
  final ink = practiceInk(context);
  return AppBar(
    title: Text(title),
    leading: leading ??
        IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const Icon(Icons.chevron_left_rounded),
          onPressed: () => Navigator.maybePop(context),
        ),
    actions: actions,
    centerTitle: true,
    backgroundColor: dark ? const Color(0xFF2C2042) : const Color(0xFFF4EDFC),
    foregroundColor: ink,
    iconTheme: IconThemeData(color: ink),
    actionsIconTheme: IconThemeData(color: ink),
    titleTextStyle: theme.textTheme.titleLarge?.copyWith(
      color: theme.colorScheme.onSurface,
      fontWeight: FontWeight.w900,
    ),
  );
}

class PracticeWidth extends StatelessWidget {
  const PracticeWidth({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: child,
        ),
      );
}

class PracticeCard extends StatelessWidget {
  const PracticeCard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: linguliaColorsOf(context).cardFill,
      elevation: 1,
      shadowColor: LinguliaTokens.brandInk.withValues(alpha: 0.18),
      shape: RoundedRectangleBorder(
        borderRadius: _radius,
        side: BorderSide(color: theme.dividerColor.withValues(alpha: 0.15)),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class PracticeButton extends StatelessWidget {
  const PracticeButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.compact = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Ink(
      decoration: BoxDecoration(
        borderRadius: _radius,
        gradient: onPressed == null ? null : _gradient,
      ),
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          shape: const RoundedRectangleBorder(borderRadius: _radius),
          foregroundColor: Colors.white,
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          minimumSize: Size(0, compact ? 48 : 54),
          padding:
              EdgeInsets.symmetric(horizontal: compact ? 12 : 16, vertical: 8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
          children: [
            Icon(icon, size: compact ? 20 : 24),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: (compact
                        ? theme.textTheme.titleSmall
                        : theme.textTheme.titleMedium)
                    ?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: onPressed == null
                      ? theme.colorScheme.onSurface.withValues(alpha: 0.52)
                      : Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PracticeFooter extends StatelessWidget {
  const PracticeFooter({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
        top: false,
        minimum:
            const EdgeInsets.fromLTRB(practicePadding, 8, practicePadding, 8),
        child: PracticeWidth(
          child: Material(type: MaterialType.transparency, child: child),
        ),
      );
}

enum PracticeTint { peach, mint, lilac, honey, rose, blue }

extension PracticePalette on PracticeTint {
  Color fill(BuildContext context) {
    final color = switch (this) {
      PracticeTint.peach => const Color(0xFFFCE2D3),
      PracticeTint.mint => const Color(0xFFD7F3E4),
      PracticeTint.lilac => const Color(0xFFEADFFE),
      PracticeTint.honey => const Color(0xFFFFEDCD),
      PracticeTint.rose => const Color(0xFFF9DEEA),
      PracticeTint.blue => const Color(0xFFDAEAFF),
    };
    return Theme.of(context).brightness == Brightness.dark
        ? Color.alphaBlend(
            color.withValues(alpha: 0.22), const Color(0xFF282035))
        : color;
  }

  Color ink(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return switch (this) {
      PracticeTint.peach =>
        dark ? const Color(0xFFFFCEA9) : const Color(0xFF99451F),
      PracticeTint.mint =>
        dark ? const Color(0xFFB6F1D5) : const Color(0xFF176846),
      PracticeTint.lilac => practiceInk(context),
      PracticeTint.honey =>
        dark ? const Color(0xFFFFE6A6) : const Color(0xFF825000),
      PracticeTint.rose =>
        dark ? const Color(0xFFFFC2DC) : const Color(0xFF983557),
      PracticeTint.blue =>
        dark ? const Color(0xFFBBD8FF) : const Color(0xFF285B95),
    };
  }
}

class PracticeIconTile extends StatelessWidget {
  const PracticeIconTile(this.icon, this.tint, {super.key});
  final IconData icon;
  final PracticeTint tint;

  @override
  Widget build(BuildContext context) => Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: tint.fill(context),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(icon, color: tint.ink(context), size: 23),
      );
}

/// Local illustration: open pages, a bookmark, chat and small sparkles.
class PracticeBook extends StatelessWidget {
  const PracticeBook({super.key, this.size = 132});
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(
          width: size,
          height: size,
          child: const CustomPaint(painter: _BookPainter()),
        ),
      );
}

class _BookPainter extends CustomPainter {
  const _BookPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 140, size.height / 140);
    void fill(Path path, Color color) =>
        canvas.drawPath(path, Paint()..color = color);
    void sparkle(double x, double y, double radius) {
      fill(
        Path()
          ..moveTo(x, y - radius)
          ..quadraticBezierTo(x + 2, y - 2, x + radius, y)
          ..quadraticBezierTo(x + 2, y + 2, x, y + radius)
          ..quadraticBezierTo(x - 2, y + 2, x - radius, y)
          ..quadraticBezierTo(x - 2, y - 2, x, y - radius)
          ..close(),
        const Color(0xFFFFBF55),
      );
    }

    sparkle(17, 47, 8);
    sparkle(30, 30, 10);
    sparkle(126, 48, 10);
    const bubble = Color(0xFF9464EF);
    fill(
      Path()
        ..moveTo(68, 34)
        ..lineTo(67, 51)
        ..quadraticBezierTo(76, 51, 82, 37)
        ..close(),
      bubble,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
          const Rect.fromLTWH(52, 5, 58, 38), const Radius.circular(17)),
      Paint()..color = bubble,
    );
    for (final x in [69.0, 81.0, 93.0]) {
      canvas.drawCircle(Offset(x, 24), 3.6, Paint()..color = Colors.white);
    }

    final cover = Path()
      ..moveTo(19, 62)
      ..quadraticBezierTo(47, 55, 71, 74)
      ..quadraticBezierTo(99, 56, 125, 68)
      ..quadraticBezierTo(132, 71, 130, 81)
      ..lineTo(119, 124)
      ..quadraticBezierTo(118, 130, 109, 127)
      ..quadraticBezierTo(84, 121, 65, 130)
      ..quadraticBezierTo(61, 133, 55, 128)
      ..quadraticBezierTo(32, 113, 9, 119)
      ..quadraticBezierTo(4, 119, 6, 110)
      ..close();
    canvas.drawShadow(cover, const Color(0xFF40207D), 4, false);
    fill(cover, const Color(0xFF754AD6));
    fill(
      Path()
        ..moveTo(88, 112)
        ..lineTo(105, 112)
        ..lineTo(101, 138)
        ..lineTo(94, 132)
        ..lineTo(85, 136)
        ..close(),
      const Color(0xFFF4986A),
    );
    fill(
      Path()
        ..moveTo(24, 55)
        ..quadraticBezierTo(47, 51, 73, 67)
        ..quadraticBezierTo(98, 56, 123, 61)
        ..lineTo(112, 119)
        ..quadraticBezierTo(90, 114, 64, 124)
        ..quadraticBezierTo(37, 107, 12, 113)
        ..close(),
      const Color(0xFFEDD3CA),
    );
    fill(
      Path()
        ..moveTo(25, 52)
        ..quadraticBezierTo(49, 47, 73, 65)
        ..lineTo(62, 117)
        ..quadraticBezierTo(39, 101, 15, 107)
        ..close(),
      const Color(0xFFFFF1E9),
    );
    fill(
      Path()
        ..moveTo(73, 65)
        ..quadraticBezierTo(98, 52, 123, 59)
        ..lineTo(112, 113)
        ..quadraticBezierTo(88, 107, 62, 117)
        ..close(),
      const Color(0xFFFFF7F1),
    );
    final lines = Paint()
      ..color = const Color(0xFFC9A39D).withValues(alpha: 0.58)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.5;
    for (final y in [66.0, 76.0, 86.0]) {
      canvas.drawPath(
          Path()
            ..moveTo(29, y)
            ..quadraticBezierTo(44, y - 2, 60, y + 8),
          lines);
      canvas.drawPath(
          Path()
            ..moveTo(82, y + 8)
            ..quadraticBezierTo(95, y + 2, 110, y + 4),
          lines);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BookPainter oldDelegate) => false;
}
