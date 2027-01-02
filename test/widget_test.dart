import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/app.dart';
import 'package:katalog_siparis/features/auth/application/auth_controller.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/presentation/widgets/catalog_search_field.dart';
import 'package:katalog_siparis/features/customers/application/customer_providers.dart';

import 'helpers/auth_overrides.dart';

void main() {
  testWidgets('Katalog ekrani urunleri Turkce fiyatla listeler',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
        overrides: signedInAs(UserRole.salesRep), child: const App()));
    await tester.pumpAndSettle();

    expect(find.text('TOPTAN KATALOG'), findsOneWidget);
    // Varsayilan sira ada gore (Turkce): ilk urun "Allık Pembe".
    expect(find.text('Allık Pembe'), findsOneWidget);
    expect(find.text('₺89,00 + KDV'), findsOneWidget);
  });

  testWidgets('Arama Turkce harflere duyarsizdir', (tester) async {
    await tester.pumpWidget(ProviderScope(
        overrides: signedInAs(UserRole.salesRep), child: const App()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'SAMPUAN ONARICI');
    // Arama 300 ms yazma durunca sunucuya gider.
    await tester.pump(CatalogSearchField.debounce);
    await tester.pumpAndSettle();

    expect(find.text('Şampuan Onarıcı 400 ml'), findsOneWidget);
    expect(find.text('Saç Kremi 350 ml'), findsNothing);
  });

  testWidgets('Urun detayi barkodla acilir ve KDV dahil fiyati gosterir',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
        overrides: signedInAs(UserRole.salesRep), child: const App()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'nemlendirici');
    await tester.pump(CatalogSearchField.debounce);
    await tester.pumpAndSettle();
    // 800x600 test ekraninda kart katin altinda kalabilir.
    await tester.ensureVisible(find.text('Nemlendirici Yüz Kremi 50 ml'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nemlendirici Yüz Kremi 50 ml'));
    await tester.pumpAndSettle();

    expect(find.text('Ürün bilgileri'), findsOneWidget);
    expect(find.text('8690000000012'), findsOneWidget);
    expect(find.text('KDV dahil (%20)'), findsOneWidget);
    expect(find.text('₺107,88'), findsOneWidget);
    // Koli fiyati: 24 x 89,90
    expect(find.text('₺2.157,60'), findsOneWidget);
  });

  testWidgets('Cikista arama metni silinir, sonraki kullanici gormez',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
        overrides: signedInAs(UserRole.salesRep), child: const App()));
    await tester.pumpAndSettle();
    final container =
        ProviderScope.containerOf(tester.element(find.byType(App)));
    final customerSearch =
        customerSearchQueryProvider(CustomerListScope.management);
    container.read(searchQueryProvider.notifier).state = 'krem';
    container.read(customerSearch.notifier).state = 'Ayşe';

    await container.read(authControllerProvider.notifier).signOut();
    await tester.pumpAndSettle();

    expect(container.read(searchQueryProvider), isEmpty);
    expect(container.read(customerSearch), isEmpty);
  });
}
