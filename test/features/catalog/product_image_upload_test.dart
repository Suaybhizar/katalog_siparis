import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:katalog_siparis/app.dart';
import 'package:katalog_siparis/core/widgets/product_image.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/application/product_image_picker.dart';
import 'package:katalog_siparis/features/catalog/data/fake_catalog_data.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/catalog/presentation/widgets/product_card.dart';
import 'package:katalog_siparis/features/catalog/presentation/widgets/product_image_upload_button.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/auth_overrides.dart';

/// 1x1 piksel PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfF'
  'cSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

/// Yuklemeleri sayar; [gate] verilirse tamamlanana kadar bekletir.
class _Repository extends FakeProductRepository {
  Completer<void>? gate;
  int uploads = 0;

  @override
  Future<String> uploadImage(String barcode, Uint8List bytes) async {
    uploads++;
    await gate?.future;
    return super.uploadImage(barcode, bytes);
  }
}

final _button = find.widgetWithText(OutlinedButton, 'Görsel yükle');

bool _enabled(WidgetTester tester, Finder button) =>
    tester.widget<OutlinedButton>(button).onPressed != null;

Future<void> _openDetail(
  WidgetTester tester, {
  UserRole role = UserRole.admin,
  Size size = const Size(390, 844),
  _Repository? repository,
  Future<Uint8List?> Function()? pick,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...signedInAs(role),
      productRepositoryProvider.overrideWithValue(repository ?? _Repository()),
      if (pick != null) productImagePickerProvider.overrideWithValue(pick),
    ],
    child: const App(),
  ));
  await tester.pumpAndSettle();

  final context = tester.element(find.byType(ProductCard).first);
  unawaited(
    GoRouter.of(context).push('/product/${FakeCatalogData.barcodeOf(1)}'),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Admin dugmeyi ve dosya notunu gorur', (tester) async {
    await _openDetail(tester);

    expect(_button, findsOneWidget);
    expect(find.text('JPG, PNG veya WebP, en fazla 2 MB'), findsOneWidget);
    expect(tester.getSize(_button).height, greaterThanOrEqualTo(48));
  });

  for (final role in UserRole.values.where((r) => r != UserRole.admin)) {
    testWidgets('${role.name} dugmeyi gormez', (tester) async {
      await _openDetail(tester, role: role);

      expect(find.text('Ürün bilgileri'), findsOneWidget);
      expect(find.text('Görsel yükle'), findsNothing);
    });
  }

  testWidgets('secilen gorsel sayfadan cikmadan gorunur', (tester) async {
    await _openDetail(tester, pick: () async => _png);
    expect(find.byType(ProductImage), findsNothing);

    await tester.tap(_button);
    await tester.pumpAndSettle();

    expect(find.text('Görsel güncellendi'), findsOneWidget);
    expect(find.byType(ProductImage), findsOneWidget);
    expect(find.text('Ürün bilgileri'), findsOneWidget);
    expect(_enabled(tester, _button), isTrue);
  });

  testWidgets('secici acikken ve yuklenirken dugme kilitli, tek istek gider',
      (tester) async {
    final repository = _Repository()..gate = Completer<void>();
    final picked = Completer<Uint8List?>();
    var picks = 0;
    await _openDetail(
      tester,
      repository: repository,
      pick: () {
        picks++;
        return picked.future;
      },
    );

    await tester.tap(_button);
    await tester.pump();
    expect(_enabled(tester, _button), isFalse);
    await tester.tap(_button);

    picked.complete(_png);
    await tester.pump();

    final loading = find.widgetWithText(OutlinedButton, 'Yükleniyor…');
    expect(loading, findsOneWidget);
    expect(_enabled(tester, loading), isFalse);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(loading);
    await tester.pump();

    // Yerlesim genise donse de suren yuklemenin kilidi korunur.
    tester.view.physicalSize = const Size(1440, 900);
    await tester.pump();
    expect(_enabled(tester, loading), isFalse);

    repository.gate!.complete();
    await tester.pumpAndSettle();

    expect(picks, 1);
    expect(repository.uploads, 1);
    expect(find.text('Görsel güncellendi'), findsOneWidget);
  });

  testWidgets('secim iptal edilirse istek gitmez', (tester) async {
    final repository = _Repository();
    await _openDetail(tester, repository: repository, pick: () async => null);

    await tester.tap(_button);
    await tester.pumpAndSettle();

    expect(repository.uploads, 0);
    expect(find.byType(SnackBar), findsNothing);
    expect(_enabled(tester, _button), isTrue);
  });

  testWidgets('gecersiz dosyada sunucu mesaji, eski gorsel kalir',
      (tester) async {
    var bytes = _png;
    await _openDetail(tester, pick: () async => bytes);
    await tester.tap(_button);
    await tester.pumpAndSettle();
    final before = tester.widget<ProductImage>(find.byType(ProductImage));

    bytes = Uint8List.fromList([1, 2, 3]);
    await tester.tap(_button);
    await tester.pumpAndSettle();

    expect(
      find.text('Yalnızca JPG, PNG veya WebP görsel yüklenebilir.'),
      findsOneWidget,
    );
    expect(
      tester.widget<ProductImage>(find.byType(ProductImage)).imageUrl,
      before.imageUrl,
    );
    expect(_enabled(tester, _button), isTrue);
  });

  testWidgets('secici hata verirse mesaj cikar', (tester) async {
    await _openDetail(tester, pick: () async => throw Exception('izin yok'));

    await tester.tap(_button);
    await tester.pumpAndSettle();

    expect(find.text('Görsel seçilemedi, tekrar deneyin.'), findsOneWidget);
    expect(_enabled(tester, _button), isTrue);
  });

  for (final size in const [Size(390, 844), Size(1440, 900)]) {
    testWidgets('${size.width.toInt()} px genislikte tasma yok',
        (tester) async {
      final repository = _Repository()..gate = Completer<void>();
      await _openDetail(
        tester,
        size: size,
        repository: repository,
        pick: () async => _png,
      );

      await tester.ensureVisible(_button);
      await tester.tap(_button);
      await tester.pump();
      expect(find.text('Yükleniyor…'), findsOneWidget);
      expect(tester.takeException(), isNull);

      repository.gate!.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('buyuk yazida dugme dar alana sigar', (tester) async {
    await tester.pumpWidget(const ProviderScope(
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: SizedBox(
              width: 288,
              child: ProductImageUploadButton(barcode: '8690000000011'),
            ),
          ),
        ),
      ),
    ));

    expect(tester.takeException(), isNull);
  });
}
