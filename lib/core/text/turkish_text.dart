/// Turkce metin yardimcilari.
///
/// Dart'in String.toLowerCase() metodu dile duyarsizdir: "I" -> "i" (dogrusu
/// "ı"), "İ" -> "i̇" (i + birlestirici nokta) olur. Bu yuzden "İstanbul"
/// aramasi "istanbul" ile eslesmez. Asagidaki fonksiyonlar bunu duzeltir.
library;

const Map<String, String> _turkishLower = {
  'I': 'ı',
  'İ': 'i',
};

const Map<String, String> _asciiFold = {
  'ı': 'i',
  'ş': 's',
  'ğ': 'g',
  'ü': 'u',
  'ö': 'o',
  'ç': 'c',
  'â': 'a',
  'î': 'i',
  'û': 'u',
};

final RegExp _whitespace = RegExp(r'\s+');

/// Turkce kurallara gore kucuk harfe cevirir: "IŞIK İLAÇ" -> "ışık ilaç".
String turkishToLowerCase(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    final ch = String.fromCharCode(rune);
    buffer.write(_turkishLower[ch] ?? ch.toLowerCase());
  }
  return buffer.toString();
}

/// Arama icin normallestirir: Turkce kucuk harf, Turkce harfler ASCII
/// karsiligina, bosluklar tek bosluga. "  Şampuan  ONARICI" -> "sampuan onarici".
///
/// Hem aranan metne hem aranan alana uygulanir; boylece kullanici
/// "sampuan", "şampuan" veya "ŞAMPUAN" yazsa da ayni urun bulunur.
String normalizeForSearch(String input) {
  final lower = turkishToLowerCase(input);
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    final ch = String.fromCharCode(rune);
    buffer.write(_asciiFold[ch] ?? ch);
  }
  return buffer.toString().trim().replaceAll(_whitespace, ' ');
}
