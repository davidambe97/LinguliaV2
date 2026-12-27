import 'package:flutter/material.dart';

import 'package:LingoMate/theme/app_theme.dart';

/// Soft elevated card used across the redesign (18–24px radii, soft shadows).
class LinguliaSurface extends StatelessWidget {
  const LinguliaSurface({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.gradient,
    this.borderRadius,
    this.clipBehavior = Clip.none,
    this.darkOutline = false,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final Gradient? gradient;
  final BorderRadius? borderRadius;
  final Clip clipBehavior;
  final bool darkOutline;

  @override
  Widget build(BuildContext context) {
    final colors = linguliaColorsOf(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final radius =
        borderRadius ?? BorderRadius.circular(LinguliaTokens.radiusMd);

    final content = Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(LinguliaTokens.spaceMd),
      clipBehavior: clipBehavior,
      decoration: BoxDecoration(
        color: gradient == null ? colors.cardFill : null,
        gradient: gradient,
        borderRadius: radius,
        boxShadow: LinguliaTokens.softShadow(dark: dark),
        border: darkOutline ? linguliaDarkOutlineBorder(context) : null,
      ),
      child: child,
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: content,
      ),
    );
  }
}

/// Compact icon-over-label shortcut used in the Home horizontal row.
class CompactShortcutTile extends StatelessWidget {
  const CompactShortcutTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = color ?? scheme.primary;

    return LinguliaSurface(
      onTap: onTap,
      darkOutline: true,
      padding: const EdgeInsets.symmetric(
        horizontal: 4,
        vertical: LinguliaTokens.spaceMd,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: accent, size: 26),
          const SizedBox(height: LinguliaTokens.spaceSm),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Two-column shortcut tile for the Home dashboard grid.
class ShortcutTile extends StatelessWidget {
  const ShortcutTile({
    super.key,
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = linguliaColorsOf(context);
    final accent = color ?? scheme.primary;

    return LinguliaSurface(
      onTap: onTap,
      padding: const EdgeInsets.all(LinguliaTokens.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  accent.withValues(alpha: 0.95),
                  accent.withValues(alpha: 0.65),
                ],
              ),
              borderRadius: BorderRadius.circular(LinguliaTokens.radiusSm),
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(height: LinguliaTokens.spaceSm),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.mutedText,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
