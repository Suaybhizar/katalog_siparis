import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:katalog_siparis/core/network/fake_problem.dart';
import 'package:katalog_siparis/core/paging/paged_result.dart';
import 'package:katalog_siparis/core/excel/excel_transfer.dart';
import 'package:katalog_siparis/features/imports/application/excel_files.dart';
import 'package:katalog_siparis/features/imports/application/import_providers.dart';
import 'package:katalog_siparis/features/imports/data/fake_import_repository.dart';
import 'package:katalog_siparis/features/imports/domain/import_job.dart';
import 'package:katalog_siparis/features/imports/presentation/import_detail_screen.dart';
import 'package:katalog_siparis/features/imports/presentation/imports_screen.dart';
import 'package:katalog_siparis/features/pricing/application/pricing_providers.dart';
import 'package:katalog_siparis/features/pricing/data/fake_pricing_repository.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/auth_overrides.dart';

ExcelFile _xlsx([String name = 'liste.xlsx']) => ExcelFile(
      name: name,
      size: 5,
      bytes: Uint8List.fromList([0x50, 0x4B, 3, 4, 9]),
    );

/// Secici: test icinde sonucu degistirilebilir (null: vazgecildi).
class _Picker {
  ExcelFile? next;

  Future<ExcelFile?> call() async => next;
}

/// Kaydedilen dosyalari sayar.
class _Saver {
  bool result = true;
  final names = <String>[];
  final bytes = <Uint8List>[];

  Future<bool> call(String fileName, Uint8List data) async {
    names.add(fileName);
    bytes.add(data);
    return result;
  }
}

/// Yanitini tamamlanana kadar bekletir; baslama sayisini tutar.
class _GatedImportRepository extends FakeImportRepository {
  final gate = Completer<void>();
  int starts = 0;

  @override
  Future<ImportJob> importProducts(ExcelFile file) async {
    starts++;
    await gate.future;
    return super.importProducts(file);
  }
}

/// Fiyat aktariminda secilen listeyi kaydeder.
class _RecordingImportRepository extends FakeImportRepository {
  int? priceListId;

  @override
  Future<ImportJob> importPrices(ExcelFile file, {required int priceListId}) {
    this.priceListId = priceListId;
    return super.importPrices(file, priceListId: priceListId);
  }
}

/// Sunucu 409 (baska aktarim suruyor) doner.
class _ConflictImportRepository extends FakeImportRepository {
  @override
  Future<ImportJob> importProducts(ExcelFile file) async => throw fakeProblem(
        409,
        'Şu anda başka bir aktarım çalışıyor; bitmesini bekleyip tekrar deneyin.',
      );
}

/// Verilen gecmis ve is ile calisir; hata raporu indirmeyi kaydeder.
class _JobRepository extends FakeImportRepository {
  _JobRepository({this.job, this.jobs = const []});

  final ImportJob? job;
  final List<ImportJobSummary> jobs;
  final downloadedIds = <int>[];

  @override
  Future<PagedResult<ImportJobSummary>> getJobs({
    int page = 1,
    int pageSize = 30,
  }) async =>
      PagedResult(
        items: jobs,
        page: 1,
        pageSize: 30,
        totalCount: jobs.length,
      );

  @override
  Future<ImportJob> getJob(int id) async => job!;

  @override
  Future<Uint8List> downloadErrors(int id) async {
    downloadedIds.add(id);
    return Uint8List.fromList([7, 8, 9]);
  }
}

/// Sablon indirme: bayt doner veya hata firlatir.
class _TemplateImportRepository extends FakeImportRepository {
  _TemplateImportRepository({this.bytes, this.error});

  final Uint8List? bytes;
  final Object? error;
  final requested = <ImportType>[];

  @override
  Future<Uint8List> downloadTemplate(ImportType type) async {
    requested.add(type);
    final e = error;
    if (e != null) throw e;
    return bytes!;
  }
}

List<RejectedRow> _sampleRejected() => const [
      RejectedRow(
        row: 4,
        values: ['8690000000013'],
        errors: [
          RowError(
            column: 'Barkod',
            message: 'Barkodun kontrol hanesi hatalı; barkodu kontrol edin.',
          ),
        ],
      ),
      RejectedRow(
        row: 7,
        values: ['8690000000029'],
        errors: [
          RowError(
            column: 'Fiyat (KDV hariç)',
            message: 'Fiyat negatif olamaz.',
          ),
        ],
      ),
    ];

ImportJob _job({
  int id = 1,
  ImportStatus status = ImportStatus.completedWithErrors,
  int total = 10,
  int success = 8,
  int rejectedRows = 2,
  List<RejectedRow>? rejected,
}) =>
    ImportJob(
      id: id,
      fileName: 'liste.xlsx',
      type: ImportType.product,
      status: status,
      totalRows: total,
      successRows: success,
      rejectedRows: rejectedRows,
      createdAt: DateTime.utc(2026, 12, 24, 21, 30),
      added: 5,
      updated: 3,
      rejected: rejected ?? _sampleRejected(),
    );

GoRouter _router(String location) => GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: '/admin/imports',
          builder: (_, __) => const ImportsScreen(),
          routes: [
            GoRoute(
              path: ':id',
              builder: (_, state) => ImportDetailScreen(
                importId: int.parse(state.pathParameters['id']!),
              ),
            ),
          ],
        ),
      ],
    );

Future<GoRouter> _pump(
  WidgetTester tester, {
  required String location,
  FakeImportRepository? repo,
  _Picker? picker,
  _Saver? saver,
  Size size = const Size(1200, 900),
  double textScale = 1,
  bool sampleData = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final router = _router(location);
  addTearDown(router.dispose);

  await tester.pumpWidget(ProviderScope(
    // Her acilis temiz baslar; onceki kapsam yeniden kullanilmaz.
    key: UniqueKey(),

    overrides: [
      ...signedOut(),
      importRepositoryProvider
          .overrideWithValue(repo ?? FakeImportRepository()),
      importUsesSampleDataProvider.overrideWithValue(sampleData),
      excelPickerProvider.overrideWithValue((picker ?? _Picker()).call),
      excelSaverProvider.overrideWithValue((saver ?? _Saver()).call),
      pricingRepositoryProvider.overrideWithValue(FakePricingRepository()),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return router;
}

/// Dosya secme dugmesi (ikonla bulunur; etiket secilen dosya adina doner).
Finder _pickButton() => find.byIcon(Icons.attach_file_rounded);

/// Baslat dugmesi (etiket "Aktarımı başlat" iken).
Finder _startButton() => find.ancestor(
      of: find.text('Aktarımı başlat'),
      matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
    );

bool _startEnabled(WidgetTester tester) =>
    tester.widget<ButtonStyleButton>(_startButton()).onPressed != null;

/// Baslat dugmesine ikonla dokunur; etiket degissede bulunur.
Finder _uploadIcon() => find.byIcon(Icons.upload_rounded);

Future<void> _choose(
    WidgetTester tester, Finder dropdown, String option) async {
  await tester.tap(dropdown);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('telefonda Yukle ve Gecmis sekmeleri gorunur', (tester) async {
    await _pump(
      tester,
      location: '/admin/imports',
      size: const Size(400, 800),
      picker: _Picker(),
    );

    expect(find.text('Excel aktarımı'), findsOneWidget);
    expect(find.text('Yükle'), findsOneWidget);
    expect(find.text('Geçmiş'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('genis ekranda TabBar yok; form ve bos gecmis birlikte gorunur',
      (tester) async {
    await _pump(tester, location: '/admin/imports', picker: _Picker());

    expect(find.byType(TabBar), findsNothing);
    expect(find.text('Aktarımı başlat'), findsOneWidget);
    expect(find.text('Henüz aktarım yok'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dosya secilmeden baslat pasif; secilince ad gorunur ve etkin',
      (tester) async {
    final picker = _Picker()..next = _xlsx();
    await _pump(tester, location: '/admin/imports', picker: picker);

    expect(_startEnabled(tester), isFalse);

    await tester.tap(_pickButton());
    await tester.pumpAndSettle();

    expect(find.text('liste.xlsx'), findsOneWidget);
    expect(_startEnabled(tester), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('urun aktarimi sonuc ekranini acar; gecmiste dosya gorunur',
      (tester) async {
    final picker = _Picker()..next = _xlsx();
    final router = await _pump(
      tester,
      location: '/admin/imports',
      repo: FakeImportRepository(),
      picker: picker,
    );

    await tester.tap(_pickButton());
    await tester.pumpAndSettle();
    await tester.tap(_uploadIcon());
    await tester.pumpAndSettle();

    expect(find.text('Aktarım sonucu'), findsOneWidget);
    expect(find.text('Hatalı satırlar var'), findsOneWidget);
    expect(find.text('Toplam: 10'), findsOneWidget);
    expect(find.text('Satır 4 · 8690000000013'), findsOneWidget);
    expect(find.textContaining('kontrol hanesi hatalı'), findsOneWidget);
    expect(tester.takeException(), isNull);

    router.go('/admin/imports');
    await tester.pumpAndSettle();

    expect(find.text('liste.xlsx'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fiyat aktarimi liste secilmeden pasif; secilince listeyle gider',
      (tester) async {
    final repo = _RecordingImportRepository();
    final picker = _Picker()..next = _xlsx();
    await _pump(tester, location: '/admin/imports', repo: repo, picker: picker);

    await tester.tap(find.text('Fiyat aktar'));
    await tester.pumpAndSettle();
    await tester.tap(_pickButton());
    await tester.pumpAndSettle();

    expect(find.text('liste.xlsx'), findsOneWidget);
    expect(_startEnabled(tester), isFalse);

    await _choose(tester, find.byType(DropdownButtonFormField<int>), 'Bayi');
    expect(_startEnabled(tester), isTrue);

    await tester.tap(_uploadIcon());
    await tester.pumpAndSettle();

    expect(repo.priceListId, 2);
    expect(find.text('Aktarım sonucu'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'gecersiz uzanti (.xls) Yalnizca .xlsx mesaji verir; baslat pasif',
      (tester) async {
    final picker = _Picker()..next = _xlsx('liste.xls');
    await _pump(tester, location: '/admin/imports', picker: picker);

    await tester.tap(_pickButton());
    await tester.pumpAndSettle();

    expect(find.textContaining('Yalnızca .xlsx'), findsOneWidget);
    expect(find.text('Excel dosyası seç'), findsOneWidget);
    expect(_startEnabled(tester), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('secici null donerse hata olmaz, onceki dosya durur',
      (tester) async {
    final picker = _Picker()..next = _xlsx();
    await _pump(tester, location: '/admin/imports', picker: picker);

    await tester.tap(_pickButton());
    await tester.pumpAndSettle();

    picker.next = null;
    await tester.tap(_pickButton());
    await tester.pumpAndSettle();

    expect(find.text('liste.xlsx'), findsOneWidget);
    expect(find.textContaining('Yalnızca .xlsx'), findsNothing);
    expect(_startEnabled(tester), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hizli iki dokunusta tek istek gider; surerken ilerleme gorunur',
      (tester) async {
    final repo = _GatedImportRepository();
    final picker = _Picker()..next = _xlsx();
    await _pump(tester, location: '/admin/imports', repo: repo, picker: picker);

    await tester.tap(_pickButton());
    await tester.pumpAndSettle();

    await tester.tap(_uploadIcon());
    await tester.pump();
    await tester.tap(_uploadIcon());
    await tester.pump();

    expect(repo.starts, 1);
    expect(find.text('Aktarılıyor…'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);

    repo.gate.complete();
    await tester.pumpAndSettle();

    expect(repo.starts, 1);
    expect(find.text('Aktarım sonucu'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('409 mesaji formda gorunur; dosya secili kalir, baslat etkin',
      (tester) async {
    final picker = _Picker()..next = _xlsx();
    await _pump(
      tester,
      location: '/admin/imports',
      repo: _ConflictImportRepository(),
      picker: picker,
    );

    await tester.tap(_pickButton());
    await tester.pumpAndSettle();
    await tester.tap(_uploadIcon());
    await tester.pumpAndSettle();

    expect(
      find.text(
          'Şu anda başka bir aktarım çalışıyor; bitmesini bekleyip tekrar deneyin.'),
      findsOneWidget,
    );
    expect(find.text('liste.xlsx'), findsOneWidget);
    expect(_startEnabled(tester), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('telefonda dosya secip Gecmis sekmesine gecince dosya kalir',
      (tester) async {
    final picker = _Picker()..next = _xlsx();
    await _pump(
      tester,
      location: '/admin/imports',
      size: const Size(400, 800),
      picker: picker,
    );

    await tester.tap(_pickButton());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Geçmiş'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yükle'));
    await tester.pumpAndSettle();

    expect(find.text('liste.xlsx'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ornek veri modunda uyari gorunur; degilse gorunmez',
      (tester) async {
    await _pump(
      tester,
      location: '/admin/imports',
      sampleData: true,
      picker: _Picker(),
    );
    expect(find.textContaining('Örnek veri modu'), findsOneWidget);

    await _pump(
      tester,
      location: '/admin/imports',
      sampleData: false,
      picker: _Picker(),
    );
    expect(find.textContaining('Örnek veri modu'), findsNothing);
  });

  testWidgets('sablon indirme kaydedici ile urun-sablonu.xlsx olarak kaydeder',
      (tester) async {
    final bytes = Uint8List.fromList([1, 2, 3, 4]);
    final repo = _TemplateImportRepository(bytes: bytes);
    final saver = _Saver();
    await _pump(tester, location: '/admin/imports', repo: repo, saver: saver);

    await tester.tap(find.text('Şablonu indir'));
    await tester.pumpAndSettle();

    expect(repo.requested, [ImportType.product]);
    expect(saver.names, ['urun-sablonu.xlsx']);
    expect(saver.bytes.single, orderedEquals(bytes));
    expect(find.text('urun-sablonu.xlsx kaydedildi.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sablon: kaydedici false donerse mesaj cikmaz', (tester) async {
    final repo = _TemplateImportRepository(bytes: Uint8List.fromList([1]));
    final saver = _Saver()..result = false;
    await _pump(tester, location: '/admin/imports', repo: repo, saver: saver);

    await tester.tap(find.text('Şablonu indir'));
    await tester.pumpAndSettle();

    expect(saver.names, ['urun-sablonu.xlsx']);
    expect(find.textContaining('kaydedildi'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sablon: sunucu hatasinda hata mesaji gorunur', (tester) async {
    final repo = _TemplateImportRepository(
      error: fakeProblem(500, 'Şablon hazırlanamadı.'),
    );
    final saver = _Saver();
    await _pump(tester, location: '/admin/imports', repo: repo, saver: saver);

    await tester.tap(find.text('Şablonu indir'));
    await tester.pumpAndSettle();

    expect(find.text('Şablon hazırlanamadı.'), findsOneWidget);
    expect(saver.names, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sonuc: hata raporu aktarim-1-hatalar.xlsx olarak kaydedilir',
      (tester) async {
    final repo = _JobRepository(job: _job());
    final saver = _Saver();
    await _pump(tester, location: '/admin/imports/1', repo: repo, saver: saver);

    await tester.tap(find.text('Hata raporunu indir'));
    await tester.pumpAndSettle();

    expect(repo.downloadedIds, [1]);
    expect(saver.names, ['aktarim-1-hatalar.xlsx']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sonuc: hatasiz istte hata raporu dugmesi yok', (tester) async {
    final repo = _JobRepository(
      job: _job(
        status: ImportStatus.completed,
        success: 10,
        rejectedRows: 0,
        rejected: const [],
      ),
    );
    await _pump(tester, location: '/admin/imports/1', repo: repo);

    expect(find.text('Aktarım sonucu'), findsOneWidget);
    expect(find.text('Hata raporunu indir'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sonuc: basarisiz istte islenmeyen satir sayisi gorunur',
      (tester) async {
    final repo = _JobRepository(
      job: _job(
        status: ImportStatus.failed,
        total: 10,
        success: 4,
        rejectedRows: 1,
        rejected: [_sampleRejected().first],
      ),
    );
    await _pump(tester, location: '/admin/imports/1', repo: repo);

    expect(find.textContaining('5 satır işlenmedi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sonuc: listede olmayan hatali satirlar sayilir', (tester) async {
    final repo = _JobRepository(
      job: _job(total: 150, success: 0, rejectedRows: 150),
    );
    await _pump(tester, location: '/admin/imports/1', repo: repo);

    expect(find.textContaining('148 hatalı satır daha var'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('320x640 ve yazi olcegi 2.0: form tasmaz (urun ve fiyat)',
      (tester) async {
    await _pump(
      tester,
      location: '/admin/imports',
      size: const Size(320, 640),
      textScale: 2,
      picker: _Picker(),
    );

    expect(find.text('Yükle'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Fiyat aktar'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('320x640 ve yazi olcegi 2.0: gecmis tasmaz (bir is varken)',
      (tester) async {
    final repo = _JobRepository(jobs: [_job()]);
    await _pump(
      tester,
      location: '/admin/imports',
      repo: repo,
      size: const Size(320, 640),
      textScale: 2,
      picker: _Picker(),
    );

    await tester.tap(find.text('Geçmiş'));
    await tester.pumpAndSettle();

    expect(find.text('liste.xlsx'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('320x640 ve yazi olcegi 2.0: sonuc ekrani tasmaz',
      (tester) async {
    final repo = _JobRepository(job: _job());
    await _pump(
      tester,
      location: '/admin/imports/1',
      repo: repo,
      size: const Size(320, 640),
      textScale: 2,
    );

    expect(find.text('Aktarım sonucu'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
