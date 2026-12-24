import '../domain/import_job.dart';

ImportType _type(Object? value) => switch (value) {
      'Product' => ImportType.product,
      'Price' => ImportType.price,
      _ => throw FormatException('Bilinmeyen aktarım türü: $value'),
    };

ImportStatus _status(Object? value) => switch (value) {
      'Pending' => ImportStatus.pending,
      'Processing' => ImportStatus.processing,
      'Completed' => ImportStatus.completed,
      'CompletedWithErrors' => ImportStatus.completedWithErrors,
      'Failed' => ImportStatus.failed,
      _ => throw FormatException('Bilinmeyen aktarım durumu: $value'),
    };

/// GET /imports ogesi.
ImportJobSummary importJobSummaryFromJson(Map<String, dynamic> json) =>
    ImportJobSummary(
      id: _int(json, 'id'),
      fileName: json['fileName'] as String,
      type: _type(json['type']),
      status: _status(json['status']),
      totalRows: _int(json, 'totalRows'),
      successRows: _int(json, 'successRows'),
      rejectedRows: _int(json, 'rejectedRows'),
      createdAt: DateTime.parse(json['createdAt'] as String).toUtc(),
    );

/// POST /imports/products|prices ve GET /imports/{id}.
ImportJob importJobFromJson(Map<String, dynamic> json) {
  final s = importJobSummaryFromJson(json);
  return ImportJob(
    id: s.id,
    fileName: s.fileName,
    type: s.type,
    status: s.status,
    totalRows: s.totalRows,
    successRows: s.successRows,
    rejectedRows: s.rejectedRows,
    createdAt: s.createdAt,
    added: _int(json, 'added'),
    updated: _int(json, 'updated'),
    restored: _int(json, 'restored'),
    priceListName: json['priceListName'] as String?,
    rejected: [
      for (final r in json['rejected'] as List<dynamic>? ?? const [])
        _rejected(r as Map<String, dynamic>),
    ],
  );
}

RejectedRow _rejected(Map<String, dynamic> json) => RejectedRow(
      row: _int(json, 'row'),
      values: [
        for (final v in json['values'] as List<dynamic>? ?? const [])
          v as String? ?? '',
      ],
      errors: [
        for (final e in json['errors'] as List<dynamic>? ?? const [])
          RowError(
            column: (e as Map<String, dynamic>)['column'] as String?,
            message: e['message'] as String,
          ),
      ],
    );

int _int(Map<String, dynamic> json, String key) =>
    (json[key] as num?)?.toInt() ?? 0;
