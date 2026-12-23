import '../../../core/formatting/istanbul_time.dart';

/// Istanbul saatiyle "15.12.2026 14:05" (D-037). Gelen deger UTC veya yerel
/// olabilir; once UTC'ye cevrilir, cihazin saat dilimi sonucu degistirmez.
String formatDateTime(DateTime value) {
  final t = value.toUtc().add(istanbulOffset);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(t.day)}.${two(t.month)}.${t.year} '
      '${two(t.hour)}:${two(t.minute)}';
}
