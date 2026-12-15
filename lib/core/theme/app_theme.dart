import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// Uygulama temasi.
///
/// Fontlar assets/fonts altinda gomulu (pubspec.yaml): internet
/// baglantisi olmadan da ayni gorunur ve testlerde ag istegi yapmaz.
/// - DMSerifDisplay: basliklar (editoryal, kozmetik ambalaj havasi)
/// - IBMPlexSans: govde metni ve fiyatlar (sayilarda net, teknik)
/// - IBMPlexMono: barkod
///
/// Not: CardTheme / InputDecorationTheme gibi alt temalar Flutter
/// surumleri arasinda degisebildigi icin kullanilmiyor; bilesen
/// stilleri dogrudan widget'larda veriliyor.
class AppTheme {
  AppTheme._();

  static const String serif = 'DMSerifDisplay';
  static const String sans = 'IBMPlexSans';
  static const String mono = 'IBMPlexMono';

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.plum,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.plum,
      onPrimary: Colors.white,
      primaryContainer: AppColors.plumSoft,
      onPrimaryContainer: AppColors.plum,
      secondary: AppColors.clay,
      onSecondary: Colors.white,
      tertiary: AppColors.champagne,
      surface: AppColors.surface,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.inkMuted,
      surfaceContainerHighest: AppColors.sunken,
      outline: AppColors.line,
      outlineVariant: AppColors.line,
      error: AppColors.error,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.porcelain,
      fontFamily: sans,
      textTheme: _textTheme,
      dividerColor: AppColors.line,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
    );
  }

  static const TextTheme _textTheme = TextTheme(
    displaySmall: TextStyle(
      fontFamily: serif,
      fontSize: 40,
      height: 1.1,
      letterSpacing: -0.5,
      color: AppColors.ink,
    ),
    headlineMedium: TextStyle(
      fontFamily: serif,
      fontSize: 30,
      height: 1.15,
      letterSpacing: -0.2,
      color: AppColors.ink,
    ),
    headlineSmall: TextStyle(
      fontFamily: serif,
      fontSize: 24,
      height: 1.2,
      color: AppColors.ink,
    ),
    titleLarge: TextStyle(
      fontFamily: sans,
      fontSize: 20,
      fontWeight: FontWeight.w600,
      color: AppColors.ink,
    ),
    titleMedium: TextStyle(
      fontFamily: sans,
      fontSize: 16,
      fontWeight: FontWeight.w600,
      color: AppColors.ink,
    ),
    titleSmall: TextStyle(
      fontFamily: sans,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: AppColors.ink,
    ),
    bodyLarge: TextStyle(
      fontFamily: sans,
      fontSize: 16,
      height: 1.5,
      color: AppColors.ink,
    ),
    bodyMedium: TextStyle(
      fontFamily: sans,
      fontSize: 14,
      height: 1.45,
      color: AppColors.ink,
    ),
    bodySmall: TextStyle(
      fontFamily: sans,
      fontSize: 12,
      height: 1.4,
      color: AppColors.inkMuted,
    ),
    labelLarge: TextStyle(
      fontFamily: sans,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
    ),
    labelMedium: TextStyle(
      fontFamily: sans,
      fontSize: 12,
      fontWeight: FontWeight.w500,
    ),
    labelSmall: TextStyle(
      fontFamily: sans,
      fontSize: 11,
      fontWeight: FontWeight.w600,
      letterSpacing: 1.2,
      color: AppColors.inkMuted,
    ),
  );

  /// Barkod ve kod gibi sabit genislikli metinler.
  static const TextStyle monoStyle = TextStyle(
    fontFamily: mono,
    fontWeight: FontWeight.w500,
    fontSize: 14,
    letterSpacing: 0.6,
    color: AppColors.ink,
  );

  /// Fiyat rakamlarinin alt alta hizali durmasi icin.
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];
}
