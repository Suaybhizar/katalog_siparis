/// Fiyat listesi (yonetim). Fiyatlar KDV haric, kurus cinsinden.
class PriceList {
  const PriceList({
    required this.id,
    required this.name,
    required this.rowVersion,
    this.isDefault = false,
    this.validFrom,
    this.validTo,
    this.isCurrentlyValid = true,
    this.itemCount = 0,
    this.customerCount = 0,
  });

  final int id;
  final String name;

  /// Musterisine liste atanmamis herkesin fiyati. Her zaman tam bir tane.
  final bool isDefault;

  /// UTC. Bos: sinir yok. Sunucuda ValidFrom <= an < ValidTo.
  final DateTime? validFrom;
  final DateTime? validTo;

  /// Su an gecerli mi (sunucu hesaplar; fiyat cozumundeki kural).
  final bool isCurrentlyValid;
  final int itemCount;
  final int customerCount;

  /// Eszamanlilik belirteci (base64).
  final String rowVersion;

  PriceListDraft toDraft() => PriceListDraft(
        name: name,
        isDefault: isDefault,
        validFrom: validFrom,
        validTo: validTo,
      );
}

class PriceListDraft {
  const PriceListDraft({
    required this.name,
    this.isDefault = false,
    this.validFrom,
    this.validTo,
  });

  final String name;
  final bool isDefault;

  /// UTC (bkz. ValidityRange).
  final DateTime? validFrom;
  final DateTime? validTo;
}

/// Listedeki bir urunun fiyati.
class PriceListItem {
  const PriceListItem({
    required this.productId,
    required this.barcode,
    required this.productName,
    required this.brandName,
    required this.basePriceKurus,
    required this.priceKurus,
  });

  final int productId;
  final String barcode;
  final String productName;
  final String brandName;
  final int basePriceKurus;
  final int priceKurus;
}

/// Fiyat girilecek urunu bulmak icin arama sonucu.
class ProductOption {
  const ProductOption({
    required this.id,
    required this.barcode,
    required this.name,
    required this.brandName,
    required this.basePriceKurus,
  });

  final int id;
  final String barcode;
  final String name;
  final String brandName;
  final int basePriceKurus;
}

class PricingPage<T> {
  const PricingPage({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.totalCount,
  });

  final List<T> items;
  final int page;
  final int pageSize;
  final int totalCount;

  bool get hasMore => page * pageSize < totalCount;
}

/// Form ve fiyat dogrulamasi: sunucudaki kurallarla ayni.
abstract final class PricingRules {
  /// 1.000.000 TL.
  static const maxPriceKurus = 100000000;

  /// Sunucunun ad cakismasi mesaji (409; eski surumden ayirmak icin).
  static const duplicateNameMessage = 'Bu adla bir fiyat listesi zaten var.';

  static String? name(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Fiyat listesi adı zorunludur.';
    if (v.length > 100) {
      return 'Fiyat listesi adı en fazla 100 karakter olabilir.';
    }
    return null;
  }

  static String? validity(DateTime? from, DateTime? to) =>
      from != null && to != null && !from.isBefore(to)
          ? 'Başlangıç tarihi bitişten önce olmalıdır.'
          : null;

  /// [kurus] null: ayristirilamadi (bos, harf, 3 ondalik...).
  static String? price(int? kurus) {
    if (kurus == null) {
      return 'Geçerli bir tutar girin (ör. 1.234,56).';
    }
    if (kurus <= 0) return 'Fiyat sıfırdan büyük olmalıdır.';
    if (kurus > maxPriceKurus) return 'Fiyat en fazla 1.000.000 olabilir.';
    return null;
  }
}
