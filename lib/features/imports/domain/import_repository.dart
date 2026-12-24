import 'dart:typed_data';

import '../../../core/paging/paged_result.dart';
import 'import_job.dart';

/// Excel aktarimi (yalnizca admin; digerlerine sunucu 403 doner).
abstract interface class ImportRepository {
  /// Hatali satirlar olsa da basarili doner; sonuc yanittadir. Baska bir
  /// aktarim surerken 409. Sunucu satirlari istek icinde isler: buyuk
  /// dosyada yanit gec gelir.
  Future<ImportJob> importProducts(ExcelFile file);

  Future<ImportJob> importPrices(ExcelFile file, {required int priceListId});

  /// En yeni once.
  Future<PagedResult<ImportJobSummary>> getJobs({
    int page = 1,
    int pageSize = 30,
  });

  Future<ImportJob> getJob(int id);

  /// Hatali satirlar (Excel); duzeltilip yeniden yuklenebilir.
  Future<Uint8List> downloadErrors(int id);

  Future<Uint8List> downloadTemplate(ImportType type);
}
