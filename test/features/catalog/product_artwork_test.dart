import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/widgets/product_image.dart';
import 'package:katalog_siparis/features/catalog/domain/product.dart';
import 'package:katalog_siparis/features/catalog/presentation/widgets/product_artwork.dart';
import 'package:katalog_siparis/features/catalog/presentation/widgets/product_card.dart';
import 'package:material_ui/material_ui.dart';

// Ag istegi olmasin diye data: adresleri; icerik onemsiz.
const _large = 'data:image/png;base64,AAAA';
const _small = 'data:image/webp;base64,BBBB';

Product _product({String? imageUrl, String? thumbnailUrl}) => Product(
      barcode: '8690000000012',
      name: 'Krem',
      brandId: 1,
      brand: 'Marka',
      categoryId: 1,
      category: 'Cilt Bakımı',
      priceKurus: 8990,
      vatRate: 20,
      imageUrl: imageUrl,
      thumbnailUrl: thumbnailUrl,
    );

void main() {
  Future<void> show(WidgetTester tester, Widget child) =>
      tester.pumpWidget(MaterialApp(
        home: Center(child: SizedBox(width: 200, height: 360, child: child)),
      ));

  String? shown(WidgetTester tester) =>
      tester.widget<ProductImage>(find.byType(ProductImage)).imageUrl;

  testWidgets('katalog karti kucuk gorseli kullanir', (tester) async {
    await show(
        tester,
        ProductCard(
          product: _product(imageUrl: _large, thumbnailUrl: _small),
        ));
    expect(shown(tester), _small);
  });

  testWidgets('kucuk gorsel yoksa buyugu gosterilir', (tester) async {
    await show(tester,
        ProductArtwork(product: _product(imageUrl: _large), thumbnail: true));
    expect(shown(tester), _large);
  });

  testWidgets('ayrinti buyuk gorseli kullanir', (tester) async {
    await show(
        tester,
        ProductArtwork(
            product: _product(imageUrl: _large, thumbnailUrl: _small)));
    expect(shown(tester), _large);
  });

  testWidgets('gorsel yoksa yalnizca yer tutucu', (tester) async {
    await show(tester, ProductArtwork(product: _product(), thumbnail: true));
    expect(find.byType(ProductImage), findsNothing);
  });
}
