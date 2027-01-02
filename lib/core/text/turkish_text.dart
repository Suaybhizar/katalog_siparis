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

/// Türkçe büyük harf: 'i' → 'İ', 'ı' → 'I'.
String turkishToUpperCase(String input) =>
    input.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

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

const _turkishAlphabet = 'aâbcçdefgğhıiîjklmnoöprsştuüûvwxyz';

/// Turkce alfabe sirasiyla karsilastirma ("Şampuan", "Saç"tan sonra gelir).
///
/// String.compareTo Unicode kod sirasina bakar ve "Ş"yi "Z"den sonraya
/// koyar; bu yuzden basit bir harf sirasi tablosu kullaniliyor.
int compareTurkish(String a, String b) {
  final x = turkishToLowerCase(a);
  final y = turkishToLowerCase(b);
  final length = x.length < y.length ? x.length : y.length;
  for (var i = 0; i < length; i++) {
    final cx = _rank(x[i]);
    final cy = _rank(y[i]);
    if (cx != cy) return cx.compareTo(cy);
  }
  return x.length.compareTo(y.length);
}

int _rank(String ch) {
  final index = _turkishAlphabet.indexOf(ch);
  // Harf olmayanlar (rakam, bosluk) harflerden once gelir.
  return index >= 0 ? 1000 + index : ch.codeUnitAt(0);
}
