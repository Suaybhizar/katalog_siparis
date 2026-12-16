/// Bosluk, kose yaricapi ve ekran kirilim noktalari.
///
/// Sabit bir olcek (4'un katlari) kullanmak, ekranlar arasinda
/// tutarli bir ritim saglar ve "sihirli sayi" kullanimini azaltir.
class AppSpace {
  AppSpace._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
}

class AppRadius {
  AppRadius._();

  static const double sm = 8;
  static const double md = 14;
  static const double lg = 20;
  static const double pill = 999;
}

/// Telefon / tablet / genis ekran ayrimi (Material 3 pencere siniflari).
class Breakpoints {
  Breakpoints._();

  /// Bunun altinda: telefon (tek sutunlu yerlesim, kategori cipleri).
  static const double medium = 600;

  /// Bunun ustunde: yatay tablet ve web (kenar cubugu, iki sutunlu detay).
  static const double expanded = 1024;

  /// Icerigin cok genis ekranlarda dagilmamasi icin ust sinir.
  static const double maxContentWidth = 1440;

  /// Urun detayi bu genislikten itibaren iki sutun (gorsel solda, bilgi sagda).
  static const double detailTwoColumn = 840;

  /// Urun detayi iceriginin en genis hali.
  static const double detailMaxWidth = 1180;
}
