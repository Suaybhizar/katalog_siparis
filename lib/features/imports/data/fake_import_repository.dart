import 'dart:typed_data';

import '../../../core/network/fake_problem.dart';
import '../../../core/paging/paged_result.dart';
import '../domain/import_job.dart';
import '../domain/import_repository.dart';

/// Ornek veri modu (USE_FAKE_API=true): Excel'i okumaz, her dosyaya ayni
/// ornek sonucu verir ve katalogu degistirmez. Ekran bunu belirtir.
class FakeImportRepository implements ImportRepository {
  final List<ImportJob> _jobs = [];

  @override
  Future<ImportJob> importProducts(ExcelFile file) async =>
      _add(ImportType.product, file);

  @override
  Future<ImportJob> importPrices(ExcelFile file,
          {required int priceListId}) async =>
      _add(ImportType.price, file, priceListName: 'Örnek liste');

  ImportJob _add(ImportType type, ExcelFile file, {String? priceListName}) {
    final error = file.validate();
    if (error != null) {
      throw fakeProblem(400, 'Gönderilen bilgiler geçersiz.', errors: {
        'file': [error],
      });
    }
    final job = ImportJob(
      id: _jobs.length + 1,
      fileName: file.name,
      type: type,
      status: ImportStatus.completedWithErrors,
      totalRows: 10,
      successRows: 8,
      rejectedRows: 2,
      createdAt: DateTime.now().toUtc(),
      added: 5,
      updated: 3,
      priceListName: priceListName,
      rejected: const [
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
      ],
    );
    _jobs.insert(0, job);
    return job;
  }

  @override
  Future<PagedResult<ImportJobSummary>> getJobs({
    int page = 1,
    int pageSize = 30,
  }) async =>
      PagedResult(
        items: _jobs.skip((page - 1) * pageSize).take(pageSize).toList(),
        page: page,
        pageSize: pageSize,
        totalCount: _jobs.length,
      );

  @override
  Future<ImportJob> getJob(int id) async =>
      _jobs.where((j) => j.id == id).firstOrNull ??
      (throw fakeProblem(404, 'Aktarım bulunamadı.'));

  @override
  Future<Uint8List> downloadErrors(int id) async => throw _noFiles();

  @override
  Future<Uint8List> downloadTemplate(ImportType type) async => throw _noFiles();

  static Exception _noFiles() =>
      fakeProblem(400, 'Örnek veri modunda dosya indirilemez.');
}
