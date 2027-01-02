import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/features/catalog/domain/product.dart';
import 'package:katalog_siparis/features/orders/presentation/widgets/add_to_cart_button.dart';
import 'package:katalog_siparis/features/orders/presentation/widgets/quantity_stepper.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fake_api.dart';

void main() {
  testWidgets('Sepet dugmelerinin dokunma alani en az 48 dp', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(ProviderScope(
      overrides: fakeApi(),
      child: MaterialApp(
        home: Scaffold(
          body: Column(children: [
            QuantityStepper(quantity: 3, onChanged: (_) {}),
            const AddToCartButton(
              compact: true,
              product: Product(
                barcode: '8690000000012',
                name: 'Krem',
                brandId: 1,
                brand: 'Marka',
                categoryId: 1,
                category: 'Bakım',
                priceKurus: 1000,
                vatRate: 20,
              ),
            ),
          ]),
        ),
      ),
    ));

    for (final button in find.byType(IconButton).evaluate()) {
      final size = button.size!;
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
