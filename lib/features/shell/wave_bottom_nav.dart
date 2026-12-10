import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:LingoMate/theme/app_theme.dart';

/// Three-destination animated wave bottom nav: Add · Home · Menu.
///
/// Home is always the center destination. Selection slides a soft wave under
/// the active icon (~350ms ease-in-out) with icon color + scale feedback.
/// Not a Material [NavigationBar] pill indicator.
class WaveBottomNav extends StatefulWidget {
  const WaveBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.destinations = const [
      WaveNavDestination(
        icon: Icons.add_circle_outline,
        selectedIcon: Icons.add_circle,
        label: 'Add',
      ),
      WaveNavDestination(
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
        label: 'Home',
      ),
      WaveNavDestination(
        icon: Icons.menu_rounded,
        selectedIcon: Icons.menu_open_rounded,
        label: 'Menu',
      ),
    ],
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<WaveNavDestination> destinations;

  @override
  State<WaveBottomNav> createState() => _WaveBottomNavState();
}

class WaveNavDestination {
  const WaveNavDestination({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

class _WaveBottomNavState extends State<WaveBottomNav>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _waveT;
  double _from = 1;
  double _to = 1;

  @override
  void initState() {
    super.initState();
    _from = widget.selectedIndex.toDouble();
    _to = _from;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _waveT = AlwaysStoppedAnimation(_to);
  }

  @override
  void didUpdateWidget(covariant WaveBottomNav oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _from = oldWidget.selectedIndex.toDouble();
      _to = widget.selectedIndex.toDouble();
      final reduce =
          MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      if (reduce) {
        _waveT = AlwaysStoppedAnimation(_to);
        _controller.value = 1;
      } else {
        _waveT = Tween<double>(begin: _from, end: _to).animate(
          CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
        );
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final waveIndex = reduceMotion ? _to : _waveT.value;
        return Semantics(
          container: true,
          label: 'Main navigation',
          child: SizedBox(
            height: 72 + bottomInset,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _WaveNavPainter(
                      selectedT: waveIndex,
                      itemCount: widget.destinations.length,
                      fill: dark ? colors.cardFill : LinguliaTokens.brandWhite,
                      waveColor: scheme.primary,
                      shadowColor: LinguliaTokens.brandInk.withValues(
                        alpha: dark ? 0.45 : 0.12,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  bottom: bottomInset,
                  child: Row(
                    children: [
                      for (var i = 0; i < widget.destinations.length; i++)
                        Expanded(
                          child: _WaveNavItem(
                            destination: widget.destinations[i],
                            selected: widget.selectedIndex == i,
                            highlight: 1 -
                                (waveIndex - i).abs().clamp(0.0, 1.0),
                            onTap: () => widget.onDestinationSelected(i),
                            primary: scheme.primary,
                            muted: colors.mutedText,
                            reduceMotion: reduceMotion,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _WaveNavItem extends StatelessWidget {
  const _WaveNavItem({
    required this.destination,
    required this.selected,
    required this.highlight,
    required this.onTap,
    required this.primary,
    required this.muted,
    required this.reduceMotion,
  });

  final WaveNavDestination destination;
  final bool selected;
  final double highlight;
  final VoidCallback onTap;
  final Color primary;
  final Color muted;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final scale = reduceMotion ? (selected ? 1.12 : 1.0) : 1.0 + 0.14 * highlight;
    final color = Color.lerp(muted, primary, highlight)!;

    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Transform.translate(
              offset: Offset(0, reduceMotion ? 0 : -6 * highlight),
              child: Transform.scale(
                scale: scale,
                child: Icon(
                  selected ? destination.selectedIcon : destination.icon,
                  color: color,
                  size: 26,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              destination.label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WaveNavPainter extends CustomPainter {
  _WaveNavPainter({
    required this.selectedT,
    required this.itemCount,
    required this.fill,
    required this.waveColor,
    required this.shadowColor,
  });

  final double selectedT;
  final int itemCount;
  final Color fill;
  final Color waveColor;
  final Color shadowColor;

  @override
  void paint(Canvas canvas, Size size) {
    final itemWidth = size.width / itemCount;
    final centerX = (selectedT + 0.5) * itemWidth;
    const waveWidth = 86.0;
    const waveDepth = 22.0;
    const corner = 22.0;

    final path = Path()
      ..moveTo(0, corner)
      ..quadraticBezierTo(0, 0, corner, 0);

    final left = centerX - waveWidth / 2;
    final right = centerX + waveWidth / 2;
    path.lineTo(left, 0);
    path.cubicTo(
      left + waveWidth * 0.22,
      0,
      centerX - waveWidth * 0.22,
      waveDepth,
      centerX,
      waveDepth,
    );
    path.cubicTo(
      centerX + waveWidth * 0.22,
      waveDepth,
      right - waveWidth * 0.22,
      0,
      right,
      0,
    );
    path.lineTo(size.width - corner, 0);
    path.quadraticBezierTo(size.width, 0, size.width, corner);
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();

    final shadowPaint = Paint()
      ..color = shadowColor
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16);
    canvas.drawPath(path.shift(const Offset(0, -2)), shadowPaint);

    final fillPaint = Paint()..color = fill;
    canvas.drawPath(path, fillPaint);

    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          waveColor.withValues(alpha: 0.28),
          waveColor.withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCircle(center: Offset(centerX, waveDepth - 4), radius: 34),
      );
    canvas.drawCircle(Offset(centerX, waveDepth - 4), 34, glow);

    final accent = Paint()
      ..color = waveColor.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(centerX, waveDepth + 2),
        width: 28,
        height: 10,
      ),
      math.pi,
      math.pi,
      false,
      accent,
    );
  }

  @override
  bool shouldRepaint(covariant _WaveNavPainter oldDelegate) {
    return oldDelegate.selectedT != selectedT ||
        oldDelegate.fill != fill ||
        oldDelegate.waveColor != waveColor;
  }
}
