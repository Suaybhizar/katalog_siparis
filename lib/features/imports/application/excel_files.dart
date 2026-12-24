import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/import_job.dart';

/// Cihazdan Excel secer; vazgecilirse null. Testlerde override edilir.
final excelPickerProvider = Provider<Future<ExcelFile?> Function()>((ref) {
  return () async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['xlsx'],
    );
    if (file == null) return null;
    final size = await file.length();
    // Cok buyuk dosya bellege alinmadan reddedilir (ExcelFile.validate).
    if (size != null && size > ExcelFile.maxBytes) {
      return ExcelFile(name: file.name, size: size, bytes: Uint8List(0));
    }
    final bytes = await file.readAsBytes();
    return ExcelFile(name: file.name, size: bytes.length, bytes: bytes);
  };
});

/// Excel'i cihaza kaydeder (web'de indirir); vazgecilirse false.
final excelSaverProvider =
    Provider<Future<bool> Function(String fileName, Uint8List bytes)>((ref) {
  return (fileName, bytes) async =>
      await FilePicker.saveFile(
        fileName: fileName,
        bytes: bytes,
        mimeType: ExcelFile.mimeType,
      ) !=
      null;
});
