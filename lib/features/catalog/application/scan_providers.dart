import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/barcode/scanned_barcode.dart';
import '../domain/product.dart';
import 'catalog_providers.dart';

/// Barkod ekraninda aranan barkod; null ise ekran yeni okuma bekliyor.
final activeBarcodeProvider = StateProvider.autoDispose<String?>((ref) => null);

/// Barkodun urunu, secili musterinin fiyatiyla; yoksa null. Barkoda bagli
/// oldugu icin geciken eski yanit yeni barkodun yerine gecmez; musteri veya
/// oturum degisince fiyat yeniden istenir.
final scannedProductProvider =
    FutureProvider.autoDispose.family<Product?, String>((ref, barcode) async {
  ref.watch(catalogSessionProvider);
  final customerId = ref.watch(pricingCustomerIdProvider);
  final candidates = barcodeCandidates(barcode);
  final found = await ref
      .watch(productRepositoryProvider)
      .getByBarcodes(candidates, customerId: customerId);
  for (final candidate in candidates) {
    for (final product in found) {
      if (product.barcode == candidate) return product;
    }
  }
  return null;
});
