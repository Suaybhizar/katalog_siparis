import 'dart:typed_data';

enum ImportType {
  product('products', 'Ürün'),
  price('prices', 'Fiyat');

  const ImportType(this.path, this.label);

  /// API yolundaki ad: /imports/products, /imports/templates/prices.
  final String path;
  final String label;
}

enum ImportStatus {
  pending,
  processing,
  completed,
  completedWithErrors,
  failed
}

/// Aktarim gecmisi satiri.
class ImportJobSummary {
  const ImportJobSummary({
    required this.id,
    required this.fileName,
    required this.type,
    required this.status,
    required this.totalRows,
    required this.successRows,
    required this.rejectedRows,
    required this.createdAt,
  });

  final int id;
  final String fileName;
  final ImportType type;
  final ImportStatus status;
  final int totalRows;
  final int successRows;
  final int rejectedRows;

  /// UTC.
  final DateTime createdAt;

  /// Yarida kesilen aktarimda hic islenmeyen satirlar.
  int get unprocessedRows => totalRows - successRows - rejectedRows;
}

/// Aktarim sonucu. [rejected] yalnizca ilk satirlardir; tamami hata
/// raporunda (Excel).
class ImportJob extends ImportJobSummary {
  const ImportJob({
    required super.id,
    required super.fileName,
    required super.type,
    required super.status,
    required super.totalRows,
    required super.successRows,
    required super.rejectedRows,
    required super.createdAt,
    this.added = 0,
    this.updated = 0,
    this.restored = 0,
    this.priceListName,
    this.rejected = const [],
  });

  final int added;
  final int updated;

  /// Silinmisken geri getirilen urunler.
  final int restored;
  final String? priceListName;
  final List<RejectedRow> rejected;
}

class RejectedRow {
  const RejectedRow({
    required this.row,
    required this.values,
    required this.errors,
  });

  /// Excel'deki satir numarasi.
  final int row;

  /// Satirin ozgun degerleri; ilki barkod.
  final List<String> values;
  final List<RowError> errors;
}

class RowError {
  const RowError({required this.message, this.column});

  /// null: hata satirin geneline ait.
  final String? column;
  final String message;
}

/// Yuklenecek dosya. Sinirdan buyuk dosyanin icerigi okunmaz.
class ExcelFile {
  const ExcelFile({
    required this.name,
    required this.size,
    required this.bytes,
  });

  static const maxBytes = 5 * 1024 * 1024;
  static const mimeType =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  final String name;
  final int size;
  final Uint8List bytes;

  /// Gecerliyse null; degilse sunucununkiyle ayni mesaj.
  String? validate() {
    if (size == 0) return 'Excel dosyası seçilmelidir.';
    if (size > maxBytes) return 'Excel dosyası en fazla 5 MB olabilir.';
    final isZip = bytes.length >= 4 &&
        bytes[0] == 0x50 &&
        bytes[1] == 0x4B &&
        bytes[2] == 0x03 &&
        bytes[3] == 0x04;
    if (!name.toLowerCase().endsWith('.xlsx') || !isZip) {
      return 'Yalnızca .xlsx biçimindeki Excel dosyası yüklenebilir.';
    }
    return null;
  }
}
