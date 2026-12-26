import 'package:flutter/material.dart';

/// Visual family: Cosmic (dark-purple board) vs Aurora (soft mountain board).
enum LinguliaThemeFamily { cosmic, aurora }

extension LinguliaThemeFamilyX on LinguliaThemeFamily {
  String get storageKey => name;

  String get label {
    switch (this) {
      case LinguliaThemeFamily.cosmic:
        return 'Cosmic';
      case LinguliaThemeFamily.aurora:
        return 'Aurora';
    }
  }

  String get subtitle {
    switch (this) {
      case LinguliaThemeFamily.cosmic:
        return 'Dark purple neon board';
      case LinguliaThemeFamily.aurora:
        return 'Soft purple mountain board';
    }
  }

  static LinguliaThemeFamily fromStorage(String? value) {
    return LinguliaThemeFamily.values.firstWhere(
      (e) => e.name == value,
      orElse: () => LinguliaThemeFamily.cosmic,
    );
  }
}

/// Extra colors beyond ColorScheme (gradients / surfaces).
class LinguliaColors extends ThemeExtension<LinguliaColors> {
  const LinguliaColors({
    required this.gradientTop,
    required this.gradientBottom,
    required this.heroAccent,
    required this.cardFill,
    required this.mutedText,
  });

  final Color gradientTop;
  final Color gradientBottom;
  final Color heroAccent;
  final Color cardFill;
  final Color mutedText;

  @override
  LinguliaColors copyWith({
    Color? gradientTop,
    Color? gradientBottom,
    Color? heroAccent,
    Color? cardFill,
    Color? mutedText,
  }) {
    return LinguliaColors(
      gradientTop: gradientTop ?? this.gradientTop,
      gradientBottom: gradientBottom ?? this.gradientBottom,
      heroAccent: heroAccent ?? this.heroAccent,
      cardFill: cardFill ?? this.cardFill,
      mutedText: mutedText ?? this.mutedText,
    );
  }

  @override
  LinguliaColors lerp(ThemeExtension<LinguliaColors>? other, double t) {
    if (other is! LinguliaColors) return this;
    return LinguliaColors(
      gradientTop: Color.lerp(gradientTop, other.gradientTop, t)!,
      gradientBottom: Color.lerp(gradientBottom, other.gradientBottom, t)!,
      heroAccent: Color.lerp(heroAccent, other.heroAccent, t)!,
      cardFill: Color.lerp(cardFill, other.cardFill, t)!,
      mutedText: Color.lerp(mutedText, other.mutedText, t)!,
    );
  }
}

class LinguliaThemes {
  static ThemeData themeFor({
    required LinguliaThemeFamily family,
    required Brightness brightness,
  }) {
    switch (family) {
      case LinguliaThemeFamily.cosmic:
        return brightness == Brightness.dark ? cosmicDark : cosmicLight;
      case LinguliaThemeFamily.aurora:
        return brightness == Brightness.dark ? auroraDark : auroraLight;
    }
  }

  // —— Theme A: Cosmic (mock: lingulia-dark-ui) ——
  static final ThemeData cosmicDark = _build(
    brightness: Brightness.dark,
    primary: const Color(0xFFB026FF),
    secondary: const Color(0xFF5B8CFF),
    scaffold: const Color(0xFF0B0118),
    surface: const Color(0xFF1C0B2B),
    onSurface: const Color(0xFFFFFFFF),
    muted: const Color(0xFFA08BB5),
    gradientTop: const Color(0xFF1A0533),
    gradientBottom: const Color(0xFF0B0118),
    heroAccent: const Color(0xFFB026FF),
    cardFill: const Color(0xCC1C0B2B),
  );

  static final ThemeData cosmicLight = _build(
    brightness: Brightness.light,
    primary: const Color(0xFF7C3AED),
    secondary: const Color(0xFF2563EB),
    scaffold: const Color(0xFFF4EEFF),
    surface: const Color(0xFFFFFFFF),
    onSurface: const Color(0xFF1A0A2E),
    muted: const Color(0xFF6B5B7A),
    gradientTop: const Color(0xFFE9D5FF),
    gradientBottom: const Color(0xFFDDD6FE),
    heroAccent: const Color(0xFF7C3AED),
    cardFill: const Color(0xFFFFFFFF),
  );

  // —— Theme B: Aurora (mock: games-retention) ——
  static final ThemeData auroraDark = _build(
    brightness: Brightness.dark,
    primary: const Color(0xFF9B6DFF),
    secondary: const Color(0xFFC4B5FD),
    scaffold: const Color(0xFF161022),
    surface: const Color(0xFF241B36),
    onSurface: const Color(0xFFF5F0FF),
    muted: const Color(0xFFB8A9D1),
    gradientTop: const Color(0xFF2A1F45),
    gradientBottom: const Color(0xFF3B2860),
    heroAccent: const Color(0xFF9B6DFF),
    cardFill: const Color(0xE6241B36),
  );

  static final ThemeData auroraLight = _build(
    brightness: Brightness.light,
    primary: const Color(0xFF7C4DFF),
    secondary: const Color(0xFFB39DDB),
    scaffold: const Color(0xFFEDE7F6),
    surface: const Color(0xFFFFFFFF),
    onSurface: const Color(0xFF2D2145),
    muted: const Color(0xFF6E6285),
    gradientTop: const Color(0xFFD7CCF5),
    gradientBottom: const Color(0xFFE8B4D4),
    heroAccent: const Color(0xFF7C4DFF),
    cardFill: const Color(0xFFFFFFFF),
  );

  static ThemeData _build({
    required Brightness brightness,
    required Color primary,
    required Color secondary,
    required Color scaffold,
    required Color surface,
    required Color onSurface,
    required Color muted,
    required Color gradientTop,
    required Color gradientBottom,
    required Color heroAccent,
    required Color cardFill,
  }) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: Colors.white,
      secondary: secondary,
      onSecondary: brightness == Brightness.dark ? Colors.white : onSurface,
      error: const Color(0xFFE57373),
      onError: Colors.white,
      surface: surface,
      onSurface: onSurface,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffold,
      appBarTheme: AppBarTheme(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: primary,
        textColor: onSurface,
      ),
      dividerColor: muted.withValues(alpha: 0.35),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: brightness == Brightness.dark
            ? surface.withValues(alpha: 0.9)
            : Colors.white,
        labelStyle: TextStyle(color: primary),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: primary.withValues(alpha: 0.5)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: primary.withValues(alpha: 0.45)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: primary, width: 2),
        ),
      ),
      extensions: [
        LinguliaColors(
          gradientTop: gradientTop,
          gradientBottom: gradientBottom,
          heroAccent: heroAccent,
          cardFill: cardFill,
          mutedText: muted,
        ),
      ],
    );
  }
}

LinguliaColors linguliaColorsOf(BuildContext context) {
  return Theme.of(context).extension<LinguliaColors>() ??
      const LinguliaColors(
        gradientTop: Color(0xFF42A5F5),
        gradientBottom: Color(0xFFCDDC39),
        heroAccent: Color(0xFF7C3AED),
        cardFill: Colors.white,
        mutedText: Colors.grey,
      );
}

/// Shared spacing / radius tokens aligned with architecture mockups.
class LinguliaTokens {
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double spaceXl = 32;

  static const double radiusSm = 12;
  static const double radiusMd = 16;
  static const double radiusLg = 24;
  static const double radiusPill = 28;

  /// Architecture / Cosmic dark board accents (also in [LinguliaThemes]).
  static const Color cosmicPrimary = Color(0xFFB026FF);
  static const Color cosmicSecondary = Color(0xFF5B8CFF);
  static const Color cosmicScaffold = Color(0xFF0B0118);
  static const Color auroraPrimary = Color(0xFF9B6DFF);
  static const Color auroraScaffold = Color(0xFF161022);
}
