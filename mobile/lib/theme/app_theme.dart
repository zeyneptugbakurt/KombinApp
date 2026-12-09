import 'package:material_ui/material_ui.dart';

/// Soft pembe + sarı tema. Renkler bilerek düşük doygunlukta tutuldu (abartısız).
class AppColors {
  static const blush = Color(0xFFE9A7B8); // ana renk: yumuşak pembe
  static const blushDark = Color(0xFFC97C92); // butonlar / vurgular
  static const butter = Color(0xFFF6DFA0); // ikincil: yumuşak sarı
  static const cream = Color(0xFFFFFAF5); // arka plan
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF3E3438); // ana metin
  static const muted = Color(0xFF8C7F84); // ikincil metin
  static const star = Color(0xFFF2C14E); // yıldızlar
}

class AppTheme {
  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.blush,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.blushDark,
      onPrimary: Colors.white,
      secondary: AppColors.butter,
      onSecondary: AppColors.ink,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.cream,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.cream,
        foregroundColor: AppColors.ink,
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: AppColors.blush.withValues(alpha: 0.25)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.blush.withValues(alpha: 0.4)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: AppColors.blush.withValues(alpha: 0.4)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.blushDark,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.butter.withValues(alpha: 0.5),
        side: BorderSide.none,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: AppColors.blush.withValues(alpha: 0.35),
      ),
    );
  }
}
