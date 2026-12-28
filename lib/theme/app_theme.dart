import 'package:flutter/material.dart';

const linguliaHeaderCorners =
    BorderRadius.vertical(bottom: Radius.circular(18));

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
        return 'Deep purple board with soft glow';
      case LinguliaThemeFamily.aurora:
        return 'Soft lavender mountain board';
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
    required this.softLavender,
    required this.success,
  });

  final Color gradientTop;
  final Color gradientBottom;
  final Color heroAccent;
  final Color cardFill;
  final Color mutedText;
  final Color softLavender;
  final Color success;

  @override
  LinguliaColors copyWith({
    Color? gradientTop,
    Color? gradientBottom,
    Color? heroAccent,
    Color? cardFill,
    Color? mutedText,
    Color? softLavender,
    Color? success,
  }) {
    return LinguliaColors(
      gradientTop: gradientTop ?? this.gradientTop,
      gradientBottom: gradientBottom ?? this.gradientBottom,
      heroAccent: heroAccent ?? this.heroAccent,
      cardFill: cardFill ?? this.cardFill,
      mutedText: mutedText ?? this.mutedText,
      softLavender: softLavender ?? this.softLavender,
      success: success ?? this.success,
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
      softLavender: Color.lerp(softLavender, other.softLavender, t)!,
      success: Color.lerp(success, other.success, t)!,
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

  // —— Theme A: Cosmic ——
  static final ThemeData cosmicDark = _build(
    brightness: Brightness.dark,
    primary: LinguliaTokens.brandPrimary,
    secondary: LinguliaTokens.brandSecondary,
    scaffold: const Color(0xFF161022),
    surface: LinguliaTokens.brandInk,
    onSurface: LinguliaTokens.brandWhite,
    muted: LinguliaTokens.brandMuted,
    gradientTop: const Color(0xFF2A1F45),
    gradientBottom: LinguliaTokens.brandInk,
    heroAccent: LinguliaTokens.brandAccent,
    cardFill: const Color(0xE62B2340),
  );

  static final ThemeData cosmicLight = _build(
    brightness: Brightness.light,
    primary: LinguliaTokens.brandPrimary,
    secondary: LinguliaTokens.brandSecondary,
    scaffold: LinguliaTokens.brandLavender,
    surface: LinguliaTokens.brandWhite,
    onSurface: LinguliaTokens.brandInk,
    muted: LinguliaTokens.brandMuted,
    gradientTop: const Color(0xFFE9E0FF),
    gradientBottom: LinguliaTokens.brandLavender,
    heroAccent: LinguliaTokens.brandAccent,
    cardFill: LinguliaTokens.brandWhite,
  );

  // —— Theme B: Aurora ——
  static final ThemeData auroraDark = _build(
    brightness: Brightness.dark,
    primary: LinguliaTokens.brandAccent,
    secondary: LinguliaTokens.brandSecondary,
    scaffold: const Color(0xFF1A1428),
    surface: const Color(0xFF241B36),
    onSurface: const Color(0xFFF5F0FF),
    muted: const Color(0xFFB8A9D1),
    gradientTop: const Color(0xFF2F2450),
    gradientBottom: const Color(0xFF1A1428),
    heroAccent: LinguliaTokens.brandPrimary,
    cardFill: const Color(0xE6241B36),
  );

  static final ThemeData auroraLight = _build(
    brightness: Brightness.light,
    primary: LinguliaTokens.brandPrimary,
    secondary: LinguliaTokens.brandSecondary,
    scaffold: const Color(0xFFF7F3FC),
    surface: LinguliaTokens.brandWhite,
    onSurface: LinguliaTokens.brandInk,
    muted: LinguliaTokens.brandMuted,
    gradientTop: const Color(0xFFD7CCF5),
    gradientBottom: const Color(0xFFE8D4F0),
    heroAccent: LinguliaTokens.brandAccent,
    cardFill: LinguliaTokens.brandWhite,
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
      error: LinguliaTokens.brandDanger,
      onError: Colors.white,
      surface: surface,
      onSurface: onSurface,
    );

    final radius = BorderRadius.circular(LinguliaTokens.radiusMd);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      // Transparent so the curved AppBar corners reveal the page behind them.
      scaffoldBackgroundColor: Colors.transparent,
      appBarTheme: AppBarTheme(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        shape:
            const RoundedRectangleBorder(borderRadius: linguliaHeaderCorners),
        centerTitle: true,
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
      ),
      cardTheme: CardThemeData(
        color: cardFill,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: radius),
        shadowColor: LinguliaTokens.brandInk.withValues(alpha: 0.12),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: primary,
        textColor: onSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LinguliaTokens.radiusSm),
        ),
      ),
      dividerColor: muted.withValues(alpha: 0.35),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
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
          borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
          borderSide: BorderSide(color: primary.withValues(alpha: 0.5)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
          borderSide: BorderSide(color: primary.withValues(alpha: 0.45)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LinguliaTokens.radiusMd),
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
          softLavender: LinguliaTokens.brandLavender,
          success: LinguliaTokens.brandSuccess,
        ),
      ],
    );
  }
}

LinguliaColors linguliaColorsOf(BuildContext context) {
  return Theme.of(context).extension<LinguliaColors>() ??
      const LinguliaColors(
        gradientTop: Color(0xFFE9E0FF),
        gradientBottom: Color(0xFFF3EEFC),
        heroAccent: LinguliaTokens.brandAccent,
        cardFill: Colors.white,
        mutedText: LinguliaTokens.brandMuted,
        softLavender: LinguliaTokens.brandLavender,
        success: LinguliaTokens.brandSuccess,
      );
}

/// White card/search outline used on Home. Dark-mode follow-up work reuses it.
Border? linguliaDarkOutlineBorder(BuildContext context) {
  if (Theme.of(context).brightness != Brightness.dark) return null;
  return Border.all(color: Colors.white, width: 2);
}

/// Shared spacing / radius / brand tokens (David-approved redesign palette).
class LinguliaTokens {
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double spaceXl = 32;

  static const double radiusSm = 18;
  static const double radiusMd = 20;
  static const double radiusLg = 24;
  static const double radiusPill = 28;

  static const Color brandPrimary = Color(0xFF6954E9);
  static const Color brandSecondary = Color(0xFF576BF5);
  static const Color brandAccent = Color(0xFF8547EF);
  static const Color brandLavender = Color(0xFFF3EEFC);
  static const Color brandWhite = Color(0xFFFFFFFF);
  static const Color brandInk = Color(0xFF211A35);
  static const Color brandMuted = Color(0xFF756D88);
  static const Color brandSuccess = Color(0xFF36B96D);
  static const Color brandDanger = Color(0xFFEF4444);

  /// Legacy aliases used by Settings theme chips.
  static const Color cosmicPrimary = brandPrimary;
  static const Color cosmicSecondary = brandSecondary;
  static const Color cosmicScaffold = brandInk;
  static const Color auroraPrimary = brandAccent;
  static const Color auroraScaffold = Color(0xFF161022);

  static List<BoxShadow> softShadow({bool dark = false}) => [
        BoxShadow(
          color: brandInk.withValues(alpha: dark ? 0.35 : 0.10),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
        BoxShadow(
          color: brandPrimary.withValues(alpha: dark ? 0.18 : 0.08),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ];

  static LinearGradient brandGradient = const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [brandPrimary, brandSecondary, brandAccent],
  );
}
