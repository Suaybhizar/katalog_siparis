/// Kullanicinin yazdigi tutari kurusa cevirir: "1.234,56" -> 123456.
///
/// Turkce yazim: virgul ondalik, nokta binlik ayirici. Kolaylik icin
/// virgulsuz tek nokta ve ardindan 1-2 hane ondalik sayilir ("89.90").
/// "₺" ve bosluklar yok sayilir. Ikiden fazla ondalik hane, hatali binlik
/// gruplama veya bozuk deger null doner (tutar sessizce yuvarlanmaz).
/// `double` kullanilmaz.
int? parseMoneyInput(String input) {
  final text = input.replaceAll('₺', '').replaceAll(RegExp(r'\s'), '');
  if (text.isEmpty) return null;

  String whole;
  var fraction = '';
  if (text.contains(',')) {
    final parts = text.split(',');
    if (parts.length != 2) return null;
    whole = parts[0];
    fraction = parts[1];
  } else {
    final dot = RegExp(r'^(\d+)\.(\d{1,2})$').firstMatch(text);
    if (dot != null) {
      whole = dot.group(1)!;
      fraction = dot.group(2)!;
    } else {
      whole = text;
    }
  }

  if (fraction.isNotEmpty && !RegExp(r'^\d{1,2}$').hasMatch(fraction)) {
    return null;
  }
  // Tam kisim: "1234" veya binlik gruplu "1.234.567".
  if (!RegExp(r'^(\d+|\d{1,3}(\.\d{3})+)$').hasMatch(whole)) return null;
  final digits = whole.replaceAll('.', '');
  if (digits.length > 13) return null;

  return int.parse(digits) * 100 + int.parse(fraction.padRight(2, '0'));
}

/// Kurusu duzenleme alani icin yazar: 123456 -> "1.234,56" (₺ isaretsiz).
String formatMoneyInput(int kurus) {
  final lira = (kurus ~/ 100).toString();
  final buffer = StringBuffer();
  for (var i = 0; i < lira.length; i++) {
    if (i > 0 && (lira.length - i) % 3 == 0) buffer.write('.');
    buffer.write(lira[i]);
  }
  return '$buffer,${(kurus % 100).toString().padLeft(2, '0')}';
}

/// API'ye gidecek metin: 123456 -> "1234.56" (D-030).
String kurusToApi(int kurus) =>
    '${kurus ~/ 100}.${(kurus % 100).toString().padLeft(2, '0')}';
