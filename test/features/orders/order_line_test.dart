import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/orders/domain/order_line.dart';

void main() {
  test('Tutar adet uzerinden hesaplanir; koli ici sayi etkilemez', () {
    const line = OrderLine(
      barcode: 'A',
      productName: 'Krem',
      unitsPerCase: 24,
      quantity: 5,
      unitPriceKurus: 8990,
      vatRate: 20,
    );
    expect(line.quantity, 5);
    expect(line.netKurus, 44950); // 5 x 89,90 = 449,50
    expect(line.vatKurus, 8990); // %20
    expect(line.grossKurus, 53940);
  });

  test('KDV yarim kurus yukari yuvarlanir', () {
    expect(vatOfKurus(1, 20), 0); // 0,2 kurus -> 0
    expect(vatOfKurus(3, 20), 1); // 0,6 kurus -> 1
    expect(vatOfKurus(25, 10), 3); // 2,5 kurus -> 3
    expect(vatOfKurus(1099, 18), 198); // 197,82 -> 198
  });

  test('Toplamlar satir KDVlerinin toplamidir (kurus farki yok)', () {
    // double ile 0.1 + 0.2 = 0.30000000000000004; int kurusla tam sonuc.
    const lines = [
      OrderLine(
        barcode: 'A',
        productName: 'A',
        quantity: 1,
        unitPriceKurus: 10,
        vatRate: 20,
      ),
      OrderLine(
        barcode: 'B',
        productName: 'B',
        quantity: 1,
        unitPriceKurus: 20,
        vatRate: 20,
      ),
    ];
    final totals = OrderTotals.of(lines);
    expect(totals.netKurus, 30);
    expect(totals.vatKurus, 2 + 4);
    expect(totals.grossKurus, 36);
    expect(totals.lineCount, 2);
    expect(totals.quantity, 2);
  });
}
