/// Siparis (veya sepet) satiri. Birim fiyat siparis aninda kopyalanir:
/// fiyat listesi sonradan degisse de eski siparisin tutari degismez.
/// Tum tutarlar kurus cinsinden int.
class OrderLine {
  const OrderLine({
    required this.barcode,
    required this.productName,
    required this.unitsPerCase,
    required this.caseCount,
    required this.unitPriceKurus,
    required this.vatRate,
  });

  final String barcode;
  final String productName;

  /// Koli ici adet. Koli bilgisi olmayan urunlerde 1.
  final int unitsPerCase;

  /// Siparis koli bazinda girilir; adet = koli x koli ici.
  final int caseCount;

  /// KDV haric birim (adet) fiyati.
  final int unitPriceKurus;

  /// KDV orani, yuzde.
  final int vatRate;

  int get quantity => caseCount * unitsPerCase;

  int get netKurus => unitPriceKurus * quantity;

  /// KDV satir bazinda hesaplanir ve yarim kurus yukari yuvarlanir;
  /// faturadaki satirlarla ayni sonucu verir.
  int get vatKurus => vatOfKurus(netKurus, vatRate);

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
    required this.caseCount,
    required this.quantity,
  });

  factory OrderTotals.of(Iterable<OrderLine> lines) {
    var net = 0, vat = 0, cases = 0, quantity = 0;
    for (final line in lines) {
      net += line.netKurus;
      vat += line.vatKurus;
      cases += line.caseCount;
      quantity += line.quantity;
    }
    return OrderTotals(
      netKurus: net,
      vatKurus: vat,
      caseCount: cases,
      quantity: quantity,
    );
  }

  final int netKurus;
  final int vatKurus;
  final int caseCount;
  final int quantity;

  int get grossKurus => netKurus + vatKurus;
}
