import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

/// Soft pembe + sarı tema. Zemin beyaz/krem ağırlıklı; pembe yalnızca
/// vurgu rengi olarak (butonlar, seçili öğeler, rozetler) kullanılır.
class AppColors {
  static const blush = Color(0xFFE9A7B8); // yumuşak pembe
  static const blushDark = Color(0xFFC97C92); // butonlar / vurgular
  static const blushSoft = Color(0xFFFBEFF2); // çok açık pembe (ikon kutuları)
  static const butter = Color(0xFFF6DFA0); // ikincil: yumuşak sarı
  static const butterSoft = Color(0xFFFDF6E3); // çok açık sarı
  static const cream = Color(0xFFFFFCF9); // arka plan
  static const surface = Color(0xFFFFFFFF);
  static const line = Color(0xFFF1E8EA); // ince kenarlıklar
  static const ink = Color(0xFF3E3438); // ana metin
  static const muted = Color(0xFF8C7F84); // ikincil metin
  static const star = Color(0xFFF2C14E); // yıldızlar
}

/// Kartlar ve kutular için ortak cam (glass) görünüm değerleri.
class AppDeco {
  static const radius = 22.0;

  static List<BoxShadow> get softShadow => [
    BoxShadow(
      color: AppColors.blushDark.withValues(alpha: 0.07),
      blurRadius: 22,
      offset: const Offset(0, 8),
    ),
  ];

  /// Yarı saydam beyaz, ince beyaz kenarlı, yumuşak gölgeli cam kutu.
  /// [color] verilirse o renk yarı saydam kullanılır.
  static BoxDecoration card({double r = radius, Color? color}) => BoxDecoration(
    color: (color ?? Colors.white).withValues(alpha: 0.6),
    borderRadius: BorderRadius.circular(r),
    border: Border.all(color: Colors.white.withValues(alpha: 0.9), width: 1.2),
    boxShadow: softShadow,
  );
}

/// Arkasını bulanıklaştıran buzlu cam kutu (alt menü, sekme çubuğu gibi
/// sabit yüzeyler için; çok sayıda kartta kullanılmaz, yavaşlatır).
class Glass extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final double opacity;
  const Glass({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(AppDeco.radius)),
    this.padding,
    this.opacity = 0.55,
  });

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: borderRadius,
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: opacity),
          borderRadius: borderRadius,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.9),
            width: 1.2,
          ),
        ),
        child: child,
      ),
    ),
  );
}

/// Her sayfanın arkasındaki yumuşak degrade zemin ve hafif renk lekeleri.
/// Cam kartlar bu zeminin üstünde "buzlu cam" gibi görünür.
class GlassBackground extends StatelessWidget {
  final Widget child;
  const GlassBackground({super.key, required this.child});

  static Widget _blob(Color color, double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
    ),
  );

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFFFFDFB),
                  Color(0xFFFDF3F5),
                  Color(0xFFFFF9EC),
                ],
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  top: -90,
                  right: -80,
                  child: _blob(AppColors.blush.withValues(alpha: 0.36), 320),
                ),
                Positioned(
                  top: 260,
                  left: -120,
                  child: _blob(AppColors.butter.withValues(alpha: 0.45), 340),
                ),
                Positioned(
                  bottom: -80,
                  right: -60,
                  child: _blob(AppColors.blush.withValues(alpha: 0.18), 280),
                ),
              ],
            ),
          ),
        ),
      ),
      Positioned.fill(child: child),
    ],
  );
}

/// Sayfa geçişleri: her sayfanın arkasına [GlassBackground] koyar, böylece
/// tüm ekranlar aynı cam zemini kullanır.
class GlassPageTransitionsBuilder extends PageTransitionsBuilder {
  const GlassPageTransitionsBuilder();
  static const _base = ZoomPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => _base.buildTransitions(
    route,
    context,
    animation,
    secondaryAnimation,
    GlassBackground(child: child),
  );
}

/// Bölüm başlığı (ör. "Öne çıkan kombinler").
class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
      ),
      ?trailing,
    ],
  );
}

/// Küçük hap biçimli rozet (ör. "AI 4.2", "Yeni").
class Pill extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color background;
  final Color foreground;
  const Pill(
    this.text, {
    super.key,
    this.icon,
    this.background = AppColors.blushSoft,
    this.foreground = AppColors.blushDark,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(30),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: foreground),
          const SizedBox(width: 4),
        ],
        Text(
          text,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: foreground,
          ),
        ),
      ],
    ),
  );
}

class AppTheme {
  static ThemeData light() {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.blush,
          brightness: Brightness.light,
        ).copyWith(
          primary: AppColors.blushDark,
          onPrimary: Colors.white,
          secondary: AppColors.butter,
          onSecondary: AppColors.ink,
          surface: AppColors.surface,
          onSurface: AppColors.ink,
          surfaceTint: Colors.transparent,
        );

    const pill = WidgetStatePropertyAll<OutlinedBorder>(StadiumBorder());
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: const BorderSide(color: AppColors.line),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: AppColors.cream,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: GlassPageTransitionsBuilder(),
          TargetPlatform.iOS: GlassPageTransitionsBuilder(),
          TargetPlatform.macOS: GlassPageTransitionsBuilder(),
          TargetPlatform.windows: GlassPageTransitionsBuilder(),
          TargetPlatform.linux: GlassPageTransitionsBuilder(),
          TargetPlatform.fuchsia: GlassPageTransitionsBuilder(),
        },
      ),
      dividerColor: AppColors.line,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDeco.radius),
          side: const BorderSide(color: AppColors.line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.7),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 14,
        ),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: AppColors.blushDark, width: 1.4),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.blushDark,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 22),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ).copyWith(shape: pill),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.blushDark,
          backgroundColor: Colors.white.withValues(alpha: 0.55),
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.95),
            width: 1.2,
          ),
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 22),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ).copyWith(shape: pill),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.blushDark)
            .copyWith(shape: pill),
      ),
      chipTheme: const ChipThemeData(
        backgroundColor: AppColors.butterSoft,
        side: BorderSide.none,
        labelStyle: TextStyle(color: AppColors.ink, fontSize: 13),
        shape: StadiumBorder(),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: Colors.white,
        unselectedLabelColor: AppColors.muted,
        labelStyle: const TextStyle(fontWeight: FontWeight.w700),
        dividerColor: Colors.transparent,
        indicatorSize: TabBarIndicatorSize.tab,
        indicator: BoxDecoration(
          color: AppColors.blushDark,
          borderRadius: BorderRadius.circular(30),
        ),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.blushDark : null,
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.blushDark,
        foregroundColor: Colors.white,
        shape: StadiumBorder(),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.blushDark,
      ),
    );
  }
}

/// Pembe-beyaz hap sekmeler (Keşfet / Takip gibi) için çerçeve.
class PillTabBar extends StatelessWidget implements PreferredSizeWidget {
  final List<Widget> tabs;
  const PillTabBar({super.key, required this.tabs});

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
    child: Glass(
      borderRadius: BorderRadius.circular(30),
      child: SizedBox(
        height: 42,
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: TabBar(tabs: tabs),
        ),
      ),
    ),
  );
}
