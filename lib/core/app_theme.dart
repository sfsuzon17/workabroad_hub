import 'package:flutter/material.dart';

/// Brand colours that are not part of Material's [ColorScheme].
/// Read them with `context.appColors`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.navy,
    required this.sidebar,
    required this.sidebarForeground,
    required this.sidebarSelected,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.muted,
    required this.border,
    required this.heroOverlay,
    required this.softBlue,
  });

  final Color navy;
  final Color sidebar;
  final Color sidebarForeground;
  final Color sidebarSelected;
  final Color success;
  final Color warning;
  final Color danger;
  final Color info;
  final Color muted;
  final Color border;
  final Color heroOverlay;
  final Color softBlue;

  static const light = AppColors(
    navy: Color(0xFF0B1F44),
    sidebar: Color(0xFF0B1F44),
    sidebarForeground: Color(0xFFD7E2F5),
    sidebarSelected: Color(0xFF1D4ED8),
    success: Color(0xFF15803D),
    warning: Color(0xFFB45309),
    danger: Color(0xFFB91C1C),
    info: Color(0xFF1D4ED8),
    muted: Color(0xFF5B6473),
    border: Color(0xFFE2E8F0),
    heroOverlay: Color(0xCC0B1F44),
    softBlue: Color(0xFFEAF1FF),
  );

  static const dark = AppColors(
    navy: Color(0xFFDCE6F8),
    sidebar: Color(0xFF0A1220),
    sidebarForeground: Color(0xFFB8C4DA),
    sidebarSelected: Color(0xFF2563EB),
    success: Color(0xFF4ADE80),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
    info: Color(0xFF93C5FD),
    muted: Color(0xFF9AA6B8),
    border: Color(0xFF2A3446),
    heroOverlay: Color(0xD9050B16),
    softBlue: Color(0xFF16233A),
  );

  @override
  AppColors copyWith({
    Color? navy,
    Color? sidebar,
    Color? sidebarForeground,
    Color? sidebarSelected,
    Color? success,
    Color? warning,
    Color? danger,
    Color? info,
    Color? muted,
    Color? border,
    Color? heroOverlay,
    Color? softBlue,
  }) {
    return AppColors(
      navy: navy ?? this.navy,
      sidebar: sidebar ?? this.sidebar,
      sidebarForeground: sidebarForeground ?? this.sidebarForeground,
      sidebarSelected: sidebarSelected ?? this.sidebarSelected,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      info: info ?? this.info,
      muted: muted ?? this.muted,
      border: border ?? this.border,
      heroOverlay: heroOverlay ?? this.heroOverlay,
      softBlue: softBlue ?? this.softBlue,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      navy: Color.lerp(navy, other.navy, t)!,
      sidebar: Color.lerp(sidebar, other.sidebar, t)!,
      sidebarForeground: Color.lerp(sidebarForeground, other.sidebarForeground, t)!,
      sidebarSelected: Color.lerp(sidebarSelected, other.sidebarSelected, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      info: Color.lerp(info, other.info, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      border: Color.lerp(border, other.border, t)!,
      heroOverlay: Color.lerp(heroOverlay, other.heroOverlay, t)!,
      softBlue: Color.lerp(softBlue, other.softBlue, t)!,
    );
  }
}

extension AppThemeContext on BuildContext {
  AppColors get appColors => Theme.of(this).extension<AppColors>() ?? AppColors.light;
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
}

class AppTheme {
  AppTheme._();

  static const _seed = Color(0xFF155EEF);

  static ThemeData light() => _build(
        ColorScheme.fromSeed(seedColor: _seed, brightness: Brightness.light).copyWith(
          primary: _seed,
          secondary: const Color(0xFFEA580C),
          tertiary: const Color(0xFF0D9488),
          surface: Colors.white,
        ),
        AppColors.light,
        const Color(0xFFF6F8FC),
      );

  static ThemeData dark() => _build(
        ColorScheme.fromSeed(seedColor: _seed, brightness: Brightness.dark).copyWith(
          primary: const Color(0xFF7AA2FF),
          secondary: const Color(0xFFFB923C),
          tertiary: const Color(0xFF2DD4BF),
          surface: const Color(0xFF111827),
        ),
        AppColors.dark,
        const Color(0xFF0B1120),
      );

  static ThemeData _build(ColorScheme scheme, AppColors colors, Color background) {
    final radius = BorderRadius.circular(12);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      extensions: [colors],
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          side: BorderSide(color: colors.border),
        ),
      ),
      dividerTheme: DividerThemeData(color: colors.border, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: colors.border)),
        enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: colors.border)),
        focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.primary, width: 1.6)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(textStyle: const TextStyle(fontWeight: FontWeight.w600)),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        side: BorderSide(color: colors.border),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
      }),
    );
  }
}

/// Vivid accent colours used for gradients, categories and charts. They are
/// chosen to stay readable with white text in both light and dark mode.
class Palette {
  Palette._();

  static const indigo = Color(0xFF6366F1);
  static const blue = Color(0xFF155EEF);
  static const cyan = Color(0xFF06B6D4);
  static const teal = Color(0xFF0D9488);
  static const green = Color(0xFF16A34A);
  static const amber = Color(0xFFD97706);
  static const orange = Color(0xFFEA580C);
  static const rose = Color(0xFFE11D48);
  static const pink = Color(0xFFDB2777);
  static const violet = Color(0xFF7C3AED);

  static const brand = LinearGradient(
    colors: [indigo, blue, cyan],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const warm = LinearGradient(colors: [rose, orange], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static const fresh = LinearGradient(colors: [teal, green], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static const royal = LinearGradient(colors: [violet, indigo], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static const sunny = LinearGradient(colors: [amber, orange], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static const sidebar = LinearGradient(
    colors: [Color(0xFF0B1F44), Color(0xFF1E1B4B)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  /// Rotating accents for lists of cards and chart series.
  static const accents = <Color>[blue, violet, teal, orange, pink, amber, green, cyan];

  static Color category(String id) {
    switch (id.toLowerCase()) {
      case 'restaurant':
        return orange;
      case 'cafe':
        return amber;
      case 'retail':
        return pink;
      case 'warehouse':
        return teal;
      case 'office':
        return indigo;
      case 'campus':
        return green;
      default:
        return blue;
    }
  }

  static LinearGradient categoryGradient(String id) {
    final c = category(id);
    return LinearGradient(
      colors: [c, Color.lerp(c, Colors.white, 0.25)!],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
  }
}
