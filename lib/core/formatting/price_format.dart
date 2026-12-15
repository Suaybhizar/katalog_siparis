import 'package:intl/intl.dart';

/// Turk lirasi bicimi (tr_TR): 123456 kurus -> "₺1.234,56".
/// Uygulamadaki tum para tutarlari kurus cinsinden int tutulur.
final NumberFormat _tryFormat = NumberFormat.currency(
  locale: 'tr_TR',
  symbol: '₺',
  decimalDigits: 2,
);

String formatKurus(int kurus) => _tryFormat.format(kurus / 100);

/// KDV haric fiyat etiketi: 8990 -> "₺89,90 + KDV".
String formatKurusExVat(int kurus) => '${formatKurus(kurus)} + KDV';
