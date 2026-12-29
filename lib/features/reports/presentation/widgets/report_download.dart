import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/excel/excel_transfer.dart';
import '../../../../core/formatting/istanbul_time.dart';
import '../../domain/order_summary_report.dart';

/// Raporun Excel dosyası; ekrandaki ilk N yerine bütün satırlar.
Future<Uint8List> downloadReport(
  WidgetRef ref,
  String report,
  ReportDateRange range, {
  Map<String, String> extra = const {},
}) =>
    ref.read(excelExporterProvider)('reports/$report.xlsx', query: {
      'from': formatApiDate(range.from),
      'to': formatApiDate(range.to),
      ...extra,
    });
