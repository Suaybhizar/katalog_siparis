import 'package:material_ui/material_ui.dart';

/// "Porselen ve erik" renk paleti.
///
/// Sicak porselen zemin + koyu erik metin: kozmetik markalarinin
/// zarif ambalaj dilini, toptan ticaretin okunakli, sakin arayuzuyle
/// birlestirir. Ekranlar renkleri dogrudan buradan alir; Material
/// ColorScheme de bu degerlerden uretilir (app_theme.dart).
class AppColors {
  AppColors._();

  // Zeminler
  static const Color porcelain = Color(0xFFF6F1EB);
  static const Color surface = Color(0xFFFFFCF9);
  static const Color sunken = Color(0xFFEFE7DF);
  static const Color line = Color(0xFFE4D9CF);

  // Metin
  static const Color ink = Color(0xFF261A22);
  static const Color inkMuted = Color(0xFF6F6169);
  static const Color inkFaint = Color(0xFF9D9097);

  // Marka
  static const Color plum = Color(0xFF4B1F37);
  static const Color plumSoft = Color(0xFFF1E4EA);
  static const Color clay = Color(0xFFB0506A);
  static const Color champagne = Color(0xFF9A7643);
  static const Color champagneSoft = Color(0xFFF3EADC);
  static const Color sage = Color(0xFF557060);
  static const Color error = Color(0xFFB3261E);
}
