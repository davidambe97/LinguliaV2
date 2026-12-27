import 'package:flutter/material.dart';

import 'package:LingoMate/theme/app_theme.dart';

/// Three-destination animated wave bottom nav: Add · Home · Menu.
///
/// Home is always the center destination. Selection slides a soft wave notch
/// along the **top edge** of the bar (~350ms ease-in-out) with icon color +
/// scale feedback. Icons sit cleanly — no purple glow, arms, pill, or splash
/// behind them.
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
      final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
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
                    painter: WaveNavPainter(
                      selectedT: waveIndex,
                      itemCount: widget.destinations.length,
                      fill: dark ? colors.cardFill : LinguliaTokens.brandWhite,
                      shadowColor: LinguliaTokens.brandInk.withValues(
                        alpha: dark ? 0.45 : 0.12,
                      ),
                      outlineColor: dark ? Colors.white : null,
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
                            highlight:
                                1 - (waveIndex - i).abs().clamp(0.0, 1.0),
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
    final scale = reduceMotion ? (selected ? 1.1 : 1.0) : 1.0 + 0.1 * highlight;
    final color = selected
        ? primary
        : Color.lerp(muted, primary, (highlight * 0.25).clamp(0.0, 1.0))!;

    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // No InkWell — Material splash painted a purple blob under every tap.
        // Keep icons on the solid bar fill below the top-edge wave trough —
        // do not lift them into the notch (that sat them on page purple).
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Transform.scale(
                scale: scale,
                child: Icon(
                  selected ? destination.selectedIcon : destination.icon,
                  color: color,
                  size: 26,
                ),
              ),
              const SizedBox(height: 4),
              _NavLabel(
                label: destination.label,
                color: color,
                selected: selected,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavLabel extends StatelessWidget {
  const _NavLabel({
    required this.label,
    required this.color,
    required this.selected,
  });

  final String label;
  final Color color;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final fill = TextStyle(
      fontSize: 11,
      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      color: color,
    );
    if (Theme.of(context).brightness != Brightness.dark) {
      return Text(label, style: fill);
    }
    return Stack(
      alignment: Alignment.center,
      children: [
        Text(
          label,
          style: fill.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = Colors.white,
          ),
        ),
        Text(label, style: fill),
      ],
    );
  }
}

/// Solid bar whose **top edge** carries a smooth concave wave notch under the
/// active destination. No secondary purple fill, glow, arc, or pill.
class WaveNavPainter extends CustomPainter {
  WaveNavPainter({
    required this.selectedT,
    required this.itemCount,
    required this.fill,
    required this.shadowColor,
    this.outlineColor,
  });

  final double selectedT;
  final int itemCount;
  final Color fill;
  final Color shadowColor;
  final Color? outlineColor;

  /// Smooth U-notch along y=0 (down into the bar). Circular-ish trough — not
  /// a flat trapezoid.
  static void _appendWaveNotch(
    Path path, {
    required double left,
    required double right,
    required double depth,
  }) {
    final width = right - left;
    final centerX = (left + right) / 2;
    path.cubicTo(
      left + width * 0.28,
      0,
      centerX - width * 0.18,
      depth,
      centerX,
      depth,
    );
    path.cubicTo(
      centerX + width * 0.18,
      depth,
      right - width * 0.28,
      0,
      right,
      0,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final itemWidth = size.width / itemCount;
    final centerX = (selectedT + 0.5) * itemWidth;
    final waveWidth = (itemWidth * 0.72).clamp(72.0, 108.0);
    const waveDepth = 14.0;
    const corner = 22.0;

    final left = (centerX - waveWidth / 2).clamp(corner, size.width - corner);
    final right = (centerX + waveWidth / 2).clamp(corner, size.width - corner);

    final path = Path()
      ..moveTo(0, corner)
      ..quadraticBezierTo(0, 0, corner, 0)
      ..lineTo(left, 0);
    _appendWaveNotch(path, left: left, right: right, depth: waveDepth);
    path
      ..lineTo(size.width - corner, 0)
      ..quadraticBezierTo(size.width, 0, size.width, corner)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final shadowPaint = Paint()
      ..color = shadowColor
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
    canvas.drawPath(path.shift(const Offset(0, -1)), shadowPaint);

    canvas.drawPath(path, Paint()..color = fill);

    final outline = outlineColor;
    if (outline != null) {
      // Clip so the 2px outline stays inside the bar, matching card borders.
      canvas.save();
      canvas.clipPath(path);
      canvas.drawPath(
        path,
        Paint()
          ..color = outline
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant WaveNavPainter oldDelegate) {
    return oldDelegate.selectedT != selectedT ||
        oldDelegate.fill != fill ||
        oldDelegate.shadowColor != shadowColor ||
        oldDelegate.outlineColor != outlineColor ||
        oldDelegate.itemCount != itemCount;
  }
}
