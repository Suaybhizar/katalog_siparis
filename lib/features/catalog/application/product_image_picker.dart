import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

/// Galeriden gorsel secer; vazgecilirse null. Testlerde override edilir.
///
/// Kucultme, telefon fotograflari 2 MB sinirina takilmasin diyedir.
final productImagePickerProvider =
    Provider<Future<Uint8List?> Function()>((ref) {
  return () async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    return file?.readAsBytes();
  };
});
