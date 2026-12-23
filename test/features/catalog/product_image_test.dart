import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/widgets/product_image.dart';
import 'package:material_ui/material_ui.dart';

/// 1x1 piksel PNG.
const _png = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfF'
    'cSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

void main() {
  Future<void> show(WidgetTester tester, String url) async {
    await tester.pumpWidget(MaterialApp(
      home:
          SizedBox(width: 100, height: 100, child: ProductImage(imageUrl: url)),
    ));
  }

  testWidgets('data: adresi gosterilir, baytlar yeniden cozulmez',
      (tester) async {
    await show(tester, _png);
    final first = tester.widget<Image>(find.byType(Image)).image;
    await show(tester, _png);

    expect(tester.widget<Image>(find.byType(Image)).image, first);
    expect(find.byIcon(Icons.spa_outlined), findsNothing);
  });

  testWidgets('cozulemeyen data: adresi yer tutucuya duser', (tester) async {
    await show(tester, 'data:image/png;base64,***');

    expect(find.byIcon(Icons.spa_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('gorsel olmayan veri yer tutucuya duser', (tester) async {
    await tester.runAsync(() async {
      await show(tester, 'data:image/png;base64,AAAA');
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.spa_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
