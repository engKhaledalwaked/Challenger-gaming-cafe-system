import 'package:flutter/material.dart';

enum AppThemeType { standard, gaming }

class AppTheme {
  // ========== Standard Theme Colors ==========
  static const Color _stdBg = Color(0xFF101418);
  static const Color _stdSurface = Color(0xFF171C22);
  static const Color _stdSurfaceElevated = Color(0xFF1E252D);
  static const Color _stdPrimary = Color(0xFF4DB6AC);
  static const Color _stdSecondary = Color(0xFF8BC34A);
  static const Color _stdWarning = Color(0xFFFFC857);
  static const Color _stdDanger = Color(0xFFFF6B6B);

  // ========== Gaming Theme Colors (Neon/Cyberpunk) ==========
  static const Color _gameBg = Color(0xFF0D0D0D);
  static const Color _gameSurface = Color(0xFF1A1A2E);
  static const Color _gameSurfaceElevated = Color(0xFF16213E);
  static const Color _gamePrimary = Color(0xFF00F5FF); // Cyan Neon
  static const Color _gameSecondary = Color(0xFFFF00FF); // Magenta Neon
  static const Color _gameAccent = Color(0xFF9D4EDD); // Electric Purple
  static const Color _gameWarning = Color(0xFFFF6B35); // Neon Orange
  static const Color _gameDanger = Color(0xFFFF0055); // Neon Red
  static const Color _gameTextPrimary = Color(0xFFFFFFFF);
  static const Color _gameTextSecondary = Color(0xFFB8B8B8);

  // ========== Standard Theme ==========
  static ThemeData get standardTheme {
    final scheme = const ColorScheme.dark(
      primary: _stdPrimary,
      secondary: _stdSecondary,
      surface: _stdSurface,
      error: _stdDanger,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: _stdBg,
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        backgroundColor: _stdBg,
        foregroundColor: Colors.white,
      ),
      cardTheme: CardThemeData(
        color: _stdSurfaceElevated,
        elevation: 1.5,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _stdSurfaceElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
      chipTheme: const ChipThemeData(
        backgroundColor: _stdSurfaceElevated,
        selectedColor: _stdPrimary,
        labelStyle: TextStyle(color: Colors.white),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(fontWeight: FontWeight.w700),
        titleLarge: TextStyle(fontWeight: FontWeight.w600),
      ),
      extensions: const [
        AppStatusColors(
          normal: _stdPrimary,
          warning: _stdWarning,
          danger: _stdDanger,
        ),
        AppGamingColors(
          isGamingTheme: false,
          accent: _stdPrimary,
          gradient: null,
          glowColor: Colors.transparent,
        ),
      ],
    );
  }

  // ========== Gaming Theme (Neon/Cyberpunk) ==========
  static ThemeData get gamingTheme {
    final scheme = ColorScheme.dark(
      primary: _gamePrimary,
      secondary: _gameSecondary,
      surface: _gameSurface,
      error: _gameDanger,
      tertiary: _gameAccent,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: _gameBg,
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        backgroundColor: _gameSurface,
        foregroundColor: _gamePrimary,
        elevation: 0,
        titleTextStyle: TextStyle(
          color: _gamePrimary,
          fontSize: 20,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
        ),
        iconTheme: IconThemeData(color: _gamePrimary),
      ),
      cardTheme: CardThemeData(
        color: _gameSurfaceElevated,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF00F5FF), width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _gameSurfaceElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _gamePrimary, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: _gamePrimary.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _gamePrimary, width: 2),
        ),
        prefixIconColor: _gamePrimary,
        suffixIconColor: _gamePrimary,
        hintStyle: TextStyle(color: _gameTextSecondary.withValues(alpha: 0.7)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: _gameSurfaceElevated,
        selectedColor: _gamePrimary,
        labelStyle: const TextStyle(color: _gameTextPrimary),
        side: BorderSide(color: _gamePrimary.withValues(alpha: 0.5)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontWeight: FontWeight.w700,
          color: _gameTextPrimary,
          letterSpacing: 0.5,
        ),
        titleLarge: TextStyle(
          fontWeight: FontWeight.w600,
          color: _gameTextPrimary,
        ),
        bodyMedium: TextStyle(color: _gameTextSecondary),
        bodySmall: TextStyle(color: _gameTextSecondary),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: _gamePrimary,
          foregroundColor: _gameBg,
          elevation: 4,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: _gamePrimary,
          side: const BorderSide(color: _gamePrimary, width: 2),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      iconTheme: const IconThemeData(color: _gamePrimary, size: 24),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: _gamePrimary,
        foregroundColor: _gameBg,
        elevation: 6,
      ),
      dividerTheme: DividerThemeData(
        color: _gamePrimary.withValues(alpha: 0.2),
        thickness: 1,
      ),
      extensions: const [
        AppStatusColors(
          normal: _gamePrimary,
          warning: _gameWarning,
          danger: _gameDanger,
        ),
        AppGamingColors(
          isGamingTheme: true,
          accent: _gamePrimary,
          gradient: LinearGradient(
            colors: [_gamePrimary, _gameSecondary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          glowColor: _gamePrimary,
        ),
      ],
    );
  }

  // ========== Dynamic Theme Selection ==========
  static ThemeData getTheme(AppThemeType type) {
    switch (type) {
      case AppThemeType.standard:
        return standardTheme;
      case AppThemeType.gaming:
        return gamingTheme;
    }
  }
}

// ========== Status Colors Extension ==========
@immutable
class AppStatusColors extends ThemeExtension<AppStatusColors> {
  final Color normal;
  final Color warning;
  final Color danger;

  const AppStatusColors({
    required this.normal,
    required this.warning,
    required this.danger,
  });

  @override
  ThemeExtension<AppStatusColors> copyWith({
    Color? normal,
    Color? warning,
    Color? danger,
  }) {
    return AppStatusColors(
      normal: normal ?? this.normal,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
    );
  }

  @override
  ThemeExtension<AppStatusColors> lerp(
    covariant ThemeExtension<AppStatusColors>? other,
    double t,
  ) {
    if (other is! AppStatusColors) return this;
    return AppStatusColors(
      normal: Color.lerp(normal, other.normal, t) ?? normal,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      danger: Color.lerp(danger, other.danger, t) ?? danger,
    );
  }
}

// ========== Gaming Colors Extension ==========
@immutable
class AppGamingColors extends ThemeExtension<AppGamingColors> {
  final bool isGamingTheme;
  final Color accent;
  final LinearGradient? gradient;
  final Color glowColor;

  const AppGamingColors({
    required this.isGamingTheme,
    required this.accent,
    this.gradient,
    required this.glowColor,
  });

  @override
  ThemeExtension<AppGamingColors> copyWith({
    bool? isGamingTheme,
    Color? accent,
    LinearGradient? gradient,
    Color? glowColor,
  }) {
    return AppGamingColors(
      isGamingTheme: isGamingTheme ?? this.isGamingTheme,
      accent: accent ?? this.accent,
      gradient: gradient ?? this.gradient,
      glowColor: glowColor ?? this.glowColor,
    );
  }

  @override
  ThemeExtension<AppGamingColors> lerp(
    covariant ThemeExtension<AppGamingColors>? other,
    double t,
  ) {
    if (other is! AppGamingColors) return this;
    return AppGamingColors(
      isGamingTheme: other.isGamingTheme,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      gradient: t < 0.5 ? gradient : other.gradient,
      glowColor: Color.lerp(glowColor, other.glowColor, t) ?? glowColor,
    );
  }
}
