/// Siparis (veya sepet) satiri. Birim fiyat siparis aninda kopyalanir:
/// fiyat listesi sonradan degisse de eski siparisin tutari degismez.
/// Tum tutarlar kurus cinsinden int.
class OrderLine {
  const OrderLine({
    required this.barcode,
    required this.productName,
    this.unitsPerCase = 1,
    required this.quantity,
    required this.unitPriceKurus,
    required this.vatRate,
    this.discountRate = 0,
    this.lineDiscountKurus,
    this.lineTotalKurus,
    this.lineVatKurus,
  });

  final String barcode;
  final String productName;

  /// Koli ici adet, yalnizca bilgi (D-044). Koli bilgisi yoksa 1.
  final int unitsPerCase;

  /// Siparis adet bazinda girilir.
  final int quantity;

  /// KDV haric birim (adet) fiyati.
  final int unitPriceKurus;

  /// KDV orani, yuzde.
  final int vatRate;

  /// Satir iskontosu, yuzde. Sepette 0; siparis satirinda sunucudan gelir.
  final double discountRate;

  /// Sunucunun hesapladigi satir tutarlari (yalnizca sunucudan gelen
  /// siparis satirlarinda dolu). Doluysa yeniden hesaplanmaz.
  final int? lineDiscountKurus;
  final int? lineTotalKurus;
  final int? lineVatKurus;

  /// Iskontodan sonra KDV haric satir tutari.
  int get netKurus => lineTotalKurus ?? unitPriceKurus * quantity;

  /// KDV satir bazinda hesaplanir ve yarim kurus yukari yuvarlanir;
  /// faturadaki satirlarla ayni sonucu verir.
  int get vatKurus => lineVatKurus ?? vatOfKurus(netKurus, vatRate);

  int get discountKurus => lineDiscountKurus ?? 0;

  int get grossKurus => netKurus + vatKurus;
}

/// KDV tutari, yarim kurus yukari yuvarlanir.
int vatOfKurus(int netKurus, int vatRatePercent) {
  final raw = netKurus * vatRatePercent;
  return raw >= 0 ? (raw + 50) ~/ 100 : -((-raw + 50) ~/ 100);
}

/// Satirlarin toplamlari. Sepet ve siparis ayni hesabi kullanir.
class OrderTotals {
  const OrderTotals({
    required this.netKurus,
    required this.vatKurus,
    required this.lineCount,
    required this.quantity,
  });

  factory OrderTotals.of(Iterable<OrderLine> lines) {
    var net = 0, vat = 0, count = 0, quantity = 0;
    for (final line in lines) {
      net += line.netKurus;
      vat += line.vatKurus;
      count++;
      quantity += line.quantity;
    }
    return OrderTotals(
      netKurus: net,
      vatKurus: vat,
      lineCount: count,
      quantity: quantity,
    );
  }

  final int netKurus;
  final int vatKurus;

  /// Satir (farkli urun) sayisi.
  final int lineCount;
  final int quantity;

  int get grossKurus => netKurus + vatKurus;
}
