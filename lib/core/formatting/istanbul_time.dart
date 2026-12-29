/// Europe/Istanbul tarihleri. Veritabaninda UTC, ekranda Istanbul (CLAUDE.md
/// §4). Turkiye 2016'dan beri yaz saati uygulamiyor, kalici olarak UTC+3;
/// bu yuzden saat dilimi paketi gerekmiyor. Kural degisirse yalnizca bu
/// dosya degisir.
const istanbulOffset = Duration(hours: 3);

/// UTC anin Istanbul'daki takvim gunu (saatsiz, `DateTime.utc` alanlariyla).
DateTime istanbulDateOf(DateTime instant) {
  final local = instant.toUtc().add(istanbulOffset);
  return DateTime.utc(local.year, local.month, local.day);
}

/// Istanbul'da [day] gununun baslangici (00:00), UTC olarak.
DateTime istanbulDayStartUtc(DateTime day) =>
    DateTime.utc(day.year, day.month, day.day).subtract(istanbulOffset);

/// API tarih parametresi: "2026-12-23" (saatsiz gun).
String formatApiDate(DateTime day) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${day.year.toString().padLeft(4, '0')}-${two(day.month)}-'
      '${two(day.day)}';
}

/// "15.12.2026" (Istanbul gunu).
String formatIstanbulDate(DateTime instant) {
  final d = istanbulDateOf(instant);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}.${d.year}';
}

/// Istanbul saatiyle "15.12.2026 14:05" (D-037). Gelen deger UTC veya yerel
/// olabilir; cihazin saat dilimi sonucu degistirmez.
String formatIstanbulDateTime(DateTime value) {
  final t = value.toUtc().add(istanbulOffset);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(t.day)}.${two(t.month)}.${t.year} '
      '${two(t.hour)}:${two(t.minute)}';
}

/// Gecerlilik araligi: ekranda gun bazinda ve iki uc dahil; sunucuda
/// baslangic dahil, bitis haric (ValidFrom <= an < ValidTo).
abstract final class ValidityRange {
  /// Ilk gecerli gunun baslangici.
  static DateTime? fromUtc(DateTime? firstDay) =>
      firstDay == null ? null : istanbulDayStartUtc(firstDay);

  /// Son gecerli gunden sonraki gunun baslangici.
  static DateTime? toUtc(DateTime? lastDay) => lastDay == null
      ? null
      : istanbulDayStartUtc(lastDay.add(const Duration(days: 1)));

  /// Sunucudaki ValidFrom'un ilk gunu.
  static DateTime? firstDay(DateTime? validFrom) =>
      validFrom == null ? null : istanbulDateOf(validFrom);

  /// Sunucudaki (haric) ValidTo'dan son gecerli gun.
  static DateTime? lastDay(DateTime? validTo) => validTo == null
      ? null
      : istanbulDateOf(validTo.subtract(const Duration(microseconds: 1)));
}
