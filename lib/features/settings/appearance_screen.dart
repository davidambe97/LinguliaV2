import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:LingoMate/features/settings/settings_chrome.dart';
import 'package:LingoMate/features/shell/home_navigation.dart';
import 'package:LingoMate/theme/app_theme.dart';
import 'package:LingoMate/theme/theme_controller.dart';

class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const BackOrLearnHomeLeading(backTooltip: 'Back'),
        centerTitle: true,
        title: const Text('Appearance'),
      ),
      body: ListenableBuilder(
        listenable: themeController,
        builder: (context, _) {
          return SettingsPageBody(
            children: [
              _ThemePreviewCard(family: themeController.family),
              const SettingsSectionHeader('Theme'),
              Row(
                children: [
                  Expanded(
                    child: _ThemeChoiceCard(
                      family: LinguliaThemeFamily.cosmic,
                      selected:
                          themeController.family == LinguliaThemeFamily.cosmic,
                      onTap: () =>
                          themeController.setFamily(LinguliaThemeFamily.cosmic),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ThemeChoiceCard(
                      family: LinguliaThemeFamily.aurora,
                      selected:
                          themeController.family == LinguliaThemeFamily.aurora,
                      onTap: () =>
                          themeController.setFamily(LinguliaThemeFamily.aurora),
                    ),
                  ),
                ],
              ),
              const SettingsSectionHeader('Display mode'),
              _DisplayModeControl(
                mode: themeController.mode,
                onChanged: themeController.setMode,
              ),
              const SizedBox(height: 10),
              Text(
                _modeHelper(themeController.mode),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: linguliaColorsOf(context).mutedText,
                    ),
              ),
            ],
          );
        },
      ),
    );
  }
}

String _modeHelper(ThemeMode mode) {
  switch (mode) {
    case ThemeMode.system:
      return 'Matches your device settings.';
    case ThemeMode.light:
      return 'Always use the light appearance.';
    case ThemeMode.dark:
      return 'Always use the dark appearance.';
  }
}

class _ThemePreviewCard extends StatelessWidget {
  const _ThemePreviewCard({required this.family});

  final LinguliaThemeFamily family;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(LinguliaTokens.radiusLg),
      child: SizedBox(
        height: 188,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _ThemeLandscapePainter(family: family)),
            Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Bonjour',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  color: LinguliaTokens.brandInk,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          Text(
                            'Hello',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: LinguliaTokens.brandMuted),
                          ),
                        ],
                      ),
                      const SizedBox(width: 16),
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: Colors.white,
                        child: Icon(
                          Icons.volume_up_rounded,
                          size: 18,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThemeChoiceCard extends StatelessWidget {
  const _ThemeChoiceCard({
    required this.family,
    required this.selected,
    required this.onTap,
  });

  final LinguliaThemeFamily family;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            key: Key('appearance_theme_${family.name}'),
            onTap: onTap,
            borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
            child: Ink(
              height: 112,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
                border: Border.all(
                  color: selected ? primary : Colors.transparent,
                  width: 3,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd - 2),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(painter: _ThemeLandscapePainter(family: family)),
                    if (selected)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: CircleAvatar(
                          radius: 12,
                          backgroundColor: primary,
                          child: const Icon(Icons.check,
                              size: 16, color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          family.label,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }
}

class _DisplayModeControl extends StatelessWidget {
  const _DisplayModeControl({
    required this.mode,
    required this.onChanged,
  });

  final ThemeMode mode;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = linguliaColorsOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.cardFill,
        borderRadius: BorderRadius.circular(LinguliaTokens.radiusPill),
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.18),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            _ModeSegment(
              key: const Key('appearance_mode_system'),
              icon: Icons.desktop_windows_outlined,
              label: 'System',
              selected: mode == ThemeMode.system,
              onTap: () => onChanged(ThemeMode.system),
            ),
            _ModeSegment(
              key: const Key('appearance_mode_light'),
              icon: Icons.wb_sunny_outlined,
              label: 'Light',
              selected: mode == ThemeMode.light,
              onTap: () => onChanged(ThemeMode.light),
            ),
            _ModeSegment(
              key: const Key('appearance_mode_dark'),
              icon: Icons.dark_mode_outlined,
              label: 'Dark',
              selected: mode == ThemeMode.dark,
              onTap: () => onChanged(ThemeMode.dark),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeSegment extends StatelessWidget {
  const _ModeSegment({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final muted = linguliaColorsOf(context).mutedText;
    return Expanded(
      child: Material(
        color: selected ? primary : Colors.transparent,
        borderRadius: BorderRadius.circular(LinguliaTokens.radiusPill),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(LinguliaTokens.radiusPill),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              children: [
                Icon(icon, size: 18, color: selected ? Colors.white : muted),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemeLandscapePainter extends CustomPainter {
  const _ThemeLandscapePainter({required this.family});

  final LinguliaThemeFamily family;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final cosmic = family == LinguliaThemeFamily.cosmic;
    final sky = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: cosmic
            ? const [Color(0xFF1B1240), Color(0xFF3A2170), Color(0xFF6A4BB0)]
            : const [Color(0xFFB9A6F0), Color(0xFFE7C7F2), Color(0xFFF6D7C8)],
      ).createShader(rect);
    canvas.drawRect(rect, sky);

    if (cosmic) {
      final star = Paint()..color = Colors.white.withValues(alpha: 0.85);
      final rng = math.Random(7);
      for (var i = 0; i < 42; i++) {
        canvas.drawCircle(
          Offset(rng.nextDouble() * size.width, rng.nextDouble() * size.height * 0.62),
          rng.nextDouble() * 1.3 + 0.4,
          star,
        );
      }
      final milky = Paint()
        ..color = Colors.white.withValues(alpha: 0.12)
        ..strokeWidth = 18
        ..style = PaintingStyle.stroke;
      canvas.drawLine(
        Offset(size.width * 0.05, size.height * 0.18),
        Offset(size.width * 0.95, size.height * 0.42),
        milky,
      );
    } else {
      final aurora = Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0x66FFFFFF),
            LinguliaTokens.brandAccent.withValues(alpha: 0.35),
            LinguliaTokens.brandSecondary.withValues(alpha: 0.28),
          ],
        ).createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 16;
      final path = Path()
        ..moveTo(0, size.height * 0.22)
        ..quadraticBezierTo(
          size.width * 0.35,
          size.height * 0.05,
          size.width * 0.7,
          size.height * 0.24,
        )
        ..quadraticBezierTo(
          size.width * 0.88,
          size.height * 0.34,
          size.width,
          size.height * 0.18,
        );
      canvas.drawPath(path, aurora);
    }

    void mountain(Color color, double peakY, double baseY) {
      final path = Path()
        ..moveTo(0, size.height)
        ..lineTo(0, baseY)
        ..lineTo(size.width * 0.22, peakY)
        ..lineTo(size.width * 0.48, baseY - 8)
        ..lineTo(size.width * 0.72, peakY + 10)
        ..lineTo(size.width, baseY + 6)
        ..lineTo(size.width, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }

    mountain(
      cosmic ? const Color(0xFF2A1B55) : const Color(0xFF8E79C9),
      size.height * 0.48,
      size.height * 0.70,
    );
    mountain(
      cosmic ? const Color(0xFF1A1238) : const Color(0xFF6D5AA8),
      size.height * 0.58,
      size.height * 0.78,
    );

    final pine = Paint()
      ..color = cosmic ? const Color(0xFF120C28) : const Color(0xFF3E3268);
    void tree(double x, double h) {
      final path = Path()
        ..moveTo(x, size.height - h)
        ..lineTo(x - 8, size.height)
        ..lineTo(x + 8, size.height)
        ..close();
      canvas.drawPath(path, pine);
    }

    tree(18, 36);
    tree(34, 28);
    tree(size.width - 22, 40);
    tree(size.width - 40, 30);
  }

  @override
  bool shouldRepaint(covariant _ThemeLandscapePainter oldDelegate) =>
      oldDelegate.family != family;
}
