import 'package:flutter/material.dart';

/// Palette de couleurs Cyberpunk/Neon pour l'application
class AppColors {
  // Couleurs principales - Theme Neon Cyberpunk
  static const Color neonPurple = Color(0xFF9D4EDD);
  static const Color neonPink = Color(0xFFFF006E);
  static const Color neonBlue = Color(0xFF00F5FF);
  static const Color neonGreen = Color(0xFF39FF14);
  static const Color electricViolet = Color(0xFF7B2CBF);

  // Backgrounds sombres
  static const Color darkBackground = Color(0xFF0D0D0D);
  static const Color darkSurface = Color(0xFF1A1A2E);
  static const Color darkCard = Color(0xFF16213E);
  static const Color darkElevated = Color(0xFF0F3460);

  // Couleurs des equipes
  static const Color teamCyan = Color(0xFF00D9FF);
  static const Color teamMagenta = Color(0xFFFF00FF);

  // Texte
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFFB8B8D1);
  static const Color textMuted = Color(0xFF6B6B8D);

  // Etats
  static const Color success = Color(0xFF00FF88);
  static const Color error = Color(0xFFFF4757);
  static const Color warning = Color(0xFFFFBE0B);
  static const Color info = Color(0xFF00B4D8);

  // Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [neonPurple, neonPink],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient backgroundGradient = LinearGradient(
    colors: [darkBackground, darkSurface, darkCard],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient neonGradient = LinearGradient(
    colors: [neonBlue, neonPurple, neonPink],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient teamCyanGradient = LinearGradient(
    colors: [teamCyan, Color(0xFF0099CC)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient teamMagentaGradient = LinearGradient(
    colors: [teamMagenta, Color(0xFFCC00CC)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Espacements standardises
class AppSpacing {
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
  static const double xxl = 48.0;
}

/// Rayons de bordure
class AppRadius {
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 24.0;
  static const double pill = 50.0;
  static const double full = 999.0;
}

/// Durees d'animation
class AppDurations {
  static const Duration fast = Duration(milliseconds: 200);
  static const Duration normal = Duration(milliseconds: 350);
  static const Duration slow = Duration(milliseconds: 500);
  static const Duration verySlow = Duration(milliseconds: 800);
}

/// Theme principal de l'application
class AppTheme {
  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.darkBackground,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.neonPurple,
        onPrimary: AppColors.textPrimary,
        secondary: AppColors.neonPink,
        onSecondary: AppColors.textPrimary,
        tertiary: AppColors.neonBlue,
        onTertiary: AppColors.darkBackground,
        error: AppColors.error,
        onError: AppColors.textPrimary,
        surface: AppColors.darkSurface,
        onSurface: AppColors.textPrimary,
      ),
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontFamily: 'Poppins',
          fontWeight: FontWeight.w800,
          fontSize: 32,
          color: AppColors.textPrimary,
          letterSpacing: 1.5,
        ),
        displayMedium: TextStyle(
          fontFamily: 'Poppins',
          fontWeight: FontWeight.w700,
          fontSize: 26,
          color: AppColors.textPrimary,
          letterSpacing: 1.2,
        ),
        titleLarge: TextStyle(
          fontFamily: 'Poppins',
          fontWeight: FontWeight.w600,
          fontSize: 22,
          color: AppColors.textPrimary,
        ),
        titleMedium: TextStyle(
          fontFamily: 'Poppins',
          fontWeight: FontWeight.w500,
          fontSize: 18,
          color: AppColors.textPrimary,
        ),
        bodyLarge: TextStyle(
          fontFamily: 'Roboto',
          fontWeight: FontWeight.normal,
          fontSize: 16,
          color: AppColors.textSecondary,
        ),
        bodyMedium: TextStyle(
          fontFamily: 'Roboto',
          fontWeight: FontWeight.normal,
          fontSize: 14,
          color: AppColors.textSecondary,
        ),
        labelLarge: TextStyle(
          fontFamily: 'Poppins',
          fontWeight: FontWeight.w600,
          fontSize: 14,
          color: AppColors.textPrimary,
          letterSpacing: 0.5,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.neonPurple,
          foregroundColor: AppColors.textPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.neonPurple,
          side: const BorderSide(color: AppColors.neonPurple, width: 2),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.neonBlue,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: AppColors.textMuted.withOpacity(0.3)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.neonPurple, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.error, width: 2),
        ),
        labelStyle: const TextStyle(color: AppColors.textSecondary),
        hintStyle: const TextStyle(color: AppColors.textMuted),
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: AppColors.neonPurple.withOpacity(0.2)),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: AppColors.textPrimary),
        titleTextStyle: TextStyle(
          fontFamily: 'Poppins',
          fontWeight: FontWeight.w600,
          fontSize: 20,
          color: AppColors.textPrimary,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.darkCard,
        contentTextStyle: const TextStyle(color: AppColors.textPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.darkSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.neonPurple,
        circularTrackColor: AppColors.darkCard,
      ),
      dividerTheme: DividerThemeData(
        color: AppColors.textMuted.withOpacity(0.2),
        thickness: 1,
      ),
    );
  }
}

/// Extensions utiles pour les couleurs
extension ColorExtensions on Color {
  Color withNeonGlow([double intensity = 0.5]) {
    return Color.lerp(this, Colors.white, intensity * 0.3)!;
  }
}

/// Decorations reutilisables
class AppDecorations {
  static BoxDecoration get glassCard => BoxDecoration(
    color: AppColors.darkCard.withOpacity(0.7),
    borderRadius: BorderRadius.circular(AppRadius.lg),
    border: Border.all(
      color: AppColors.neonPurple.withOpacity(0.3),
      width: 1,
    ),
    boxShadow: [
      BoxShadow(
        color: AppColors.neonPurple.withOpacity(0.1),
        blurRadius: 20,
        spreadRadius: 2,
      ),
    ],
  );

  static BoxDecoration get neonBorder => BoxDecoration(
    borderRadius: BorderRadius.circular(AppRadius.lg),
    border: Border.all(
      color: AppColors.neonPurple,
      width: 2,
    ),
    boxShadow: [
      BoxShadow(
        color: AppColors.neonPurple.withOpacity(0.4),
        blurRadius: 15,
        spreadRadius: 1,
      ),
    ],
  );

  static BoxDecoration teamCyanDecoration() => BoxDecoration(
    gradient: AppColors.teamCyanGradient,
    borderRadius: BorderRadius.circular(AppRadius.md),
    boxShadow: [
      BoxShadow(
        color: AppColors.teamCyan.withOpacity(0.4),
        blurRadius: 12,
        spreadRadius: 1,
      ),
    ],
  );

  static BoxDecoration teamMagentaDecoration() => BoxDecoration(
    gradient: AppColors.teamMagentaGradient,
    borderRadius: BorderRadius.circular(AppRadius.md),
    boxShadow: [
      BoxShadow(
        color: AppColors.teamMagenta.withOpacity(0.4),
        blurRadius: 12,
        spreadRadius: 1,
      ),
    ],
  );
}
