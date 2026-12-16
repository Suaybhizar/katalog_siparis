/// API'den gelen tutari kurusa cevirir (D-030).
///
/// API tutari metin olarak gonderir ("89.90"). Eski veya baska kaynaklar
/// sayi da gonderebilir (89.9). Ikisi de once metne cevrilir ve hane hane
/// okunur; `double` ile carpma yapilmaz (0.29 * 100 = 28.999...).
///
/// Ikiden fazla ondalik hane, bilimsel gosterim veya bozuk deger
/// [FormatException] firlatir: tutar sessizce yuvarlanmaz.
int parseMoneyToKurus(Object? value) {
  final text = switch (value) {
    String s => s.trim(),
    int i => i.toString(),
    double d when d.isFinite => d.toString(),
    _ => throw FormatException('Tutar geçersiz: $value'),
  };

  final match = _money.firstMatch(text);
  if (match == null) {
    throw FormatException('Tutar geçersiz: $value');
  }

  final negative = match.group(1) != null;
  final lira = int.parse(match.group(2)!);
  final fraction = (match.group(3) ?? '').padRight(2, '0');
  final kurus = lira * 100 + int.parse(fraction);
  return negative ? -kurus : kurus;
}

/// Isaret, tam kisim, en fazla iki ondalik hane. "89", "89.9", "89.90", "-3.20".
final RegExp _money = RegExp(r'^(-)?(\d{1,13})(?:\.(\d{1,2}))?$');
