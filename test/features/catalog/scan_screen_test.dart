import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/app.dart';
import 'package:katalog_siparis/features/auth/domain/user_role.dart';
import 'package:katalog_siparis/features/catalog/application/catalog_providers.dart';
import 'package:katalog_siparis/features/catalog/data/fake_catalog_data.dart';
import 'package:katalog_siparis/features/catalog/data/fake_product_repository.dart';
import 'package:katalog_siparis/features/catalog/domain/product.dart';
import 'package:katalog_siparis/features/catalog/domain/product_repository.dart';
import 'package:katalog_siparis/features/catalog/presentation/scan/barcode_camera.dart';
import 'package:katalog_siparis/features/catalog/presentation/scan/camera_problem_view.dart';
import 'package:katalog_siparis/features/catalog/presentation/scan/scan_screen.dart';

import '../../helpers/auth_overrides.dart';

const _phone = Size(400, 860);

// Ornek katalogdan gercek barkodlar (fake_catalog_data.dart).
final _cream = FakeCatalogData.barcodeOf(1); // genel 89,90; C001 ozel 75,00
const _creamName = 'Nemlendirici Yüz Kremi 50 ml';
final _jel = FakeCatalogData.barcodeOf(2); // genel 64,50
const _jelName = 'Yüz Temizleme Jeli 200 ml';
final _unknown = FakeCatalogData.barcodeOf(99); // katalogda yok

/// Kontrol hanesi bozuk: gercek barkodun son hanesi bir fazla.
final _badCheck =
    _cream.substring(0, 12) + ((int.parse(_cream[12]) + 1) % 10).toString();

/// Kameranin okudugu barkodu teste gondermek icin yakalanan geri cagri.
ValueChanged<String>? _cameraRead;

Widget _fakeCamera(ValueChanged<String> onRead) {
  _cameraRead = onRead;
  return const ColoredBox(
    key: Key('fake-camera'),
    color: Color(0xFF000000),
  );
}

/// Sahte depo: ilk barkod aramasi hata verir, sonrakiler gercek sahte depoya gider.
class _FlakyRepository extends FakeProductRepository {
  bool _failNext = true;

  @override
  Future<List<Product>> getByBarcodes(
    Iterable<String> barcodes, {
    String? customerId,
  }) async {
    if (_failNext) {
      _failNext = false;
      throw Exception('Sunucuya ulaşılamadı.');
    }
    return super.getByBarcodes(barcodes, customerId: customerId);
  }
}

/// Uygulamayi acar, katalogdaki barkod dugmesiyle /scan'e gider.
Future<void> _open(
  WidgetTester tester, {
  bool mobile = false,
  UserRole role = UserRole.salesRep,
  ProductRepository? repo,
  Size size = _phone,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      ...signedInAs(role),
      barcodeCameraProvider.overrideWith((ref) => mobile ? _fakeCamera : null),
      productRepositoryProvider
          .overrideWithValue(repo ?? FakeProductRepository()),
    ],
    child: const App(),
  ));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip(mobile ? 'Barkod okut' : 'Barkod gir'));
  await tester.pumpAndSettle();
}

// Katalog da arkada agacta kalir; tum sorgular tarama ekranina sinirlanir.
final _scan = find.byType(ScanScreen);

Finder _inScan(Finder finder) => find.descendant(of: _scan, matching: finder);

Finder _manualField() => _inScan(find.byType(TextField)).first;

Finder _name(String name) => _inScan(find.text(name));

Finder _price(String text) => _inScan(find.text(text, findRichText: true));

Future<void> _typeBarcode(WidgetTester tester, String code) async {
  await tester.enterText(_manualField(), code);
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
}

/// Kamerada okunmus ya da yazilmis Krem barkodu: hangi yoldan gelirse gelsin.
Future<void> _showCream(WidgetTester tester, bool mobile) async {
  if (mobile) {
    _cameraRead!(_cream);
    await tester.pumpAndSettle();
  } else {
    await _typeBarcode(tester, _cream);
  }
}

void main() {
  group('Web (kamera yok)', () {
    testWidgets('Baslik Barkod gir, kamera yok, ipucu gorunur', (tester) async {
      await _open(tester);

      expect(find.text('Barkod gir'), findsOneWidget);
      expect(find.byKey(const Key('fake-camera')), findsNothing);
      expect(
        _inScan(find.text(
            "Barkodu yazıp Enter'a basın veya barkod okuyucuyla okutun.")),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('Barkod yazip Enter: urun karti ve fiyat; alan odagi korunur',
        (tester) async {
      await _open(tester);
      await _typeBarcode(tester, _cream);

      expect(_name(_creamName), findsOneWidget);
      expect(_price('₺89,90 + KDV'), findsOneWidget);

      final field =
          tester.widget<EditableText>(_inScan(find.byType(EditableText)).first);
      expect(field.focusNode.hasFocus, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Kamerasiz art arda iki barkod: ikinci urun gosterilir',
        (tester) async {
      await _open(tester);
      await _typeBarcode(tester, _cream);
      await _typeBarcode(tester, _jel);

      expect(_name(_jelName), findsOneWidget);
      expect(_name(_creamName), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Hatali kontrol hanesi: hata mesaji, kart yok', (tester) async {
      await _open(tester);
      await _typeBarcode(tester, _badCheck);

      expect(_inScan(find.text('Barkod hatalı; rakamları kontrol edin.')),
          findsOneWidget);
      expect(_name(_creamName), findsNothing);
      expect(_inScan(find.text('Ürün bulunamadı')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Kayitli olmayan gecerli barkod: Ürün bulunamadı',
        (tester) async {
      await _open(tester);
      await _typeBarcode(tester, _unknown);

      expect(_inScan(find.text('Ürün bulunamadı')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Depo hata verince Ürün aranamadı; Tekrar dene urunu getirir',
        (tester) async {
      await _open(tester, repo: _FlakyRepository());
      await _typeBarcode(tester, _cream);

      expect(_inScan(find.text('Ürün aranamadı')), findsOneWidget);
      expect(_name(_creamName), findsNothing);

      await tester.tap(_inScan(find.text('Tekrar dene')));
      await tester.pumpAndSettle();

      expect(_inScan(find.text('Ürün aranamadı')), findsNothing);
      expect(_name(_creamName), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Mobil (kamera var)', () {
    testWidgets('Sahte kameradan okuma kart acar; baslik Barkod okut',
        (tester) async {
      await _open(tester, mobile: true);

      expect(find.text('Barkod okut'), findsOneWidget);
      _cameraRead!(_cream);
      await tester.pumpAndSettle();

      expect(_name(_creamName), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Kart aciken gelen baska barkod yok sayilir', (tester) async {
      await _open(tester, mobile: true);
      _cameraRead!(_cream);
      await tester.pumpAndSettle();

      _cameraRead!(_jel);
      await tester.pumpAndSettle();

      expect(_name(_creamName), findsOneWidget);
      expect(_name(_jelName), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets("Vazgec sonrasi baska barkod kabul edilir", (tester) async {
      await _open(tester, mobile: true);
      _cameraRead!(_cream);
      await tester.pumpAndSettle();

      await tester.tap(_inScan(find.text('Vazgeç')));
      await tester.pumpAndSettle();
      expect(_name(_creamName), findsNothing);

      _cameraRead!(_jel);
      await tester.pumpAndSettle();

      expect(_name(_jelName), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Gecersiz metin atlanir: hata yok, kart yok', (tester) async {
      await _open(tester, mobile: true);

      _cameraRead!('abc');
      _cameraRead!('1234x');
      _cameraRead!(_badCheck);
      await tester.pumpAndSettle();

      expect(_name(_creamName), findsNothing);
      expect(_inScan(find.text('Barkod yalnızca rakamlardan oluşur.')),
          findsNothing);
      expect(_inScan(find.text('Barkod hatalı; rakamları kontrol edin.')),
          findsNothing);
      expect(
        _inScan(find.text('Barkodu kameraya gösterin veya yukarıya yazın.')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('Kamera varken elle giris de calisir', (tester) async {
      await _open(tester, mobile: true);
      await _typeBarcode(tester, _jel);

      expect(_name(_jelName), findsOneWidget);
      expect(find.byKey(const Key('fake-camera')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('CameraProblemView', () {
    Future<void> pumpProblem(
      WidgetTester tester,
      CameraProblem problem, {
      VoidCallback? onRetry,
      VoidCallback? onOpenSettings,
    }) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 360,
            child: CameraProblemView(
              problem: problem,
              onRetry: onRetry ?? () {},
              onOpenSettings: onOpenSettings ?? () {},
            ),
          ),
        ),
      ));
    }

    for (final problem in CameraProblem.values) {
      testWidgets('Her sorun icin baslik ve aciklama: ${problem.name}',
          (tester) async {
        await pumpProblem(tester, problem);

        expect(find.text(problem.title), findsOneWidget);
        expect(find.textContaining(problem.message), findsOneWidget);
        expect(find.textContaining('Barkodu elle de yazabilirsiniz.'),
            findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
        'Izin kapaliyken Ayarlari ac ve Tekrar dene dogru callbacki cagirir',
        (tester) async {
      var opened = 0;
      var retried = 0;
      await pumpProblem(
        tester,
        CameraProblem.permission,
        onOpenSettings: () {
          opened++;
        },
        onRetry: () {
          retried++;
        },
      );

      await tester.tap(find.text('Ayarları aç'));
      expect(opened, 1);
      expect(retried, 0);

      await tester.tap(find.text('Tekrar dene'));
      expect(opened, 1);
      expect(retried, 1);
    });

    testWidgets('Kullanimda ve acilamadi: Tekrar dene var, Ayarlari ac yok',
        (tester) async {
      for (final problem in [CameraProblem.inUse, CameraProblem.failed]) {
        await pumpProblem(tester, problem);
        expect(find.text('Tekrar dene'), findsOneWidget, reason: '$problem');
        expect(find.text('Ayarları aç'), findsNothing, reason: '$problem');
      }
    });

    testWidgets('Kamera bulunamadi: dugme yok', (tester) async {
      await pumpProblem(tester, CameraProblem.missing);

      expect(find.text('Ayarları aç'), findsNothing);
      expect(find.text('Tekrar dene'), findsNothing);
      expect(find.byType(OutlinedButton), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
    });
  });

  group('Yerlesim', () {
    const sizes = [Size(360, 640), Size(800, 1280), Size(1280, 800)];

    for (final size in sizes) {
      final label = '${size.width.toInt()}x${size.height.toInt()}';
      for (final mobile in [false, true]) {
        final mode = mobile ? 'kamera' : 'web';
        for (final scale in [1.0, 2.0]) {
          testWidgets(
              'Kart acikken tasma yok: $label, $mode, metin olcegi $scale',
              (tester) async {
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            addTearDown(
                tester.platformDispatcher.clearTextScaleFactorTestValue);
            await _open(tester, mobile: mobile, size: size);
            await _showCream(tester, mobile);

            expect(_name(_creamName), findsOneWidget);
            expect(tester.takeException(), isNull);
          });
        }

        testWidgets('Klavye acikken tasma yok: $label, $mode', (tester) async {
          await _open(tester, mobile: mobile, size: size);
          await _showCream(tester, mobile);

          await tester.tap(_manualField());
          tester.view.viewInsets = const FakeViewPadding(bottom: 320);
          addTearDown(tester.view.resetViewInsets);
          await tester.pumpAndSettle();

          expect(_name(_creamName), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
