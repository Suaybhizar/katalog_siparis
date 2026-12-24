import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/env.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_error.dart';
import '../../../core/paging/paged_controller.dart';
import '../../../core/paging/paged_result.dart';
import '../../catalog/application/catalog_providers.dart';
import '../../catalog/application/product_admin_providers.dart';
import '../../pricing/application/pricing_providers.dart';
import '../data/api_import_repository.dart';
import '../data/fake_import_repository.dart';
import '../domain/import_job.dart';
import '../domain/import_repository.dart';

/// Excel aktarimi (yalnizca admin). Arayuzdeki rol kontrolu gorunum
/// icindir; sunucu admin olmayana 403 doner.
final importRepositoryProvider = Provider<ImportRepository>((ref) {
  if (Env.useFakeApi) return FakeImportRepository();
  return ApiImportRepository(ref.watch(dioProvider));
});

/// Ornek veri modunda dosya okunmaz; ekran bunu yazar.
final importUsesSampleDataProvider = Provider<bool>((ref) => Env.useFakeApi);

/// Aktarim gecmisi, en yeni once.
class ImportJobsController extends PagedListController<ImportJobSummary> {
  @override
  void watchInputs() => ref.watch(importRepositoryProvider);

  @override
  Future<PagedResult<ImportJobSummary>> load(int page) =>
      ref.read(importRepositoryProvider).getJobs(page: page);

  @override
  Object keyOf(ImportJobSummary item) => item.id;
}

final importJobsProvider = AsyncNotifierProvider.autoDispose<
    ImportJobsController,
    PagedState<ImportJobSummary>>(ImportJobsController.new);

final importJobProvider =
    FutureProvider.autoDispose.family<ImportJob, int>((ref, id) {
  return ref.watch(importRepositoryProvider).getJob(id);
});

/// Suren yukleme ve son hatasi.
class ImportUploadState {
  const ImportUploadState({
    this.fileName,
    this.error,
    this.fileRejected = false,
  });

  /// Doluysa bu dosya aktariliyor.
  final String? fileName;
  final String? error;

  /// Dosya gecersiz (400): ayni icerikle yeniden denemek anlamsiz.
  final bool fileRejected;

  bool get running => fileName != null;
}

/// Yukleme. autoDispose degil: ekrandan cikilsa da aktarim surer, donunce
/// durumu gorunur. Oturum degisince sifirlanir.
class ImportUploadController extends Notifier<ImportUploadState> {
  static const unknownResultMessage =
      'Sunucudan yanıt alınamadı. Aktarım kısmen veya tamamen yapılmış '
      'olabilir; yeniden yüklemeden önce geçmişi kontrol edin.';

  int _session = 0;

  @override
  ImportUploadState build() {
    _session++;
    ref.watch(catalogSessionProvider);
    return const ImportUploadState();
  }

  /// Sonuc; hata olduysa veya baska bir yukleme suruyorsa null.
  /// [priceListId] yalnizca fiyat aktariminda.
  Future<ImportJob?> upload(ExcelFile file, {int? priceListId}) async {
    if (state.running) return null;
    final session = _session;
    final repository = ref.read(importRepositoryProvider);
    state = ImportUploadState(fileName: file.name);
    try {
      final job = priceListId == null
          ? await repository.importProducts(file)
          : await repository.importPrices(file, priceListId: priceListId);
      if (session != _session) return null;
      state = const ImportUploadState();
      return job;
    } catch (error) {
      if (session != _session) return null;
      state = ImportUploadState(
        error:
            _maybeSent(error) ? unknownResultMessage : apiErrorMessage(error),
        fileRejected:
            error is DioException && error.response?.statusCode == 400,
      );
      return null;
    } finally {
      // Hatada da: yarida kesilen aktarim bazi satirlari yazmis olabilir.
      if (session == _session) _refresh();
    }
  }

  /// Baglanti dosya gonderilirken veya yanit beklenirken mi koptu? Oncesinde
  /// (oturum denetimi, baglanti kurulamadi) kopmussa aktarim baslamamistir.
  static bool _maybeSent(Object error) =>
      isConnectionError(error) &&
      error is DioException &&
      error.type != DioExceptionType.connectionTimeout &&
      error.requestOptions.path.startsWith('/imports/');

  void clearError() {
    if (state.error != null) state = const ImportUploadState();
  }

  void _refresh() {
    ref.invalidate(importJobsProvider);
    ref.invalidate(adminProductsProvider);
    ref.invalidate(adminProductProvider);
    ref.invalidate(catalogProvider);
    ref.invalidate(productByBarcodeProvider);
    ref.invalidate(priceListsProvider);
    ref.invalidate(priceListProvider);
    ref.invalidate(priceListItemsProvider);
  }
}

final importUploadProvider =
    NotifierProvider<ImportUploadController, ImportUploadState>(
        ImportUploadController.new);
