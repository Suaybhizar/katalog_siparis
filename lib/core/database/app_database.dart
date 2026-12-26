import 'package:drift/drift.dart';

part 'app_database.g.dart';

/// Cihazdaki veritabani (D-050): cevrimdisi katalog ve gonderilmeyi bekleyen
/// siparisler. Yalnizca Android'de acilir. Tutarlar kurus cinsinden int.
///
/// Tablo degisirse: [AppDatabase.schemaVersion] artirilir, `onUpgrade` yazilir
/// ve `dart run build_runner build` ile app_database.g.dart yenilenir.

/// Oturumdaki kullaniciya gore cozulmus katalog. Bayide kendi fiyati, diger
/// rollerde genel fiyat; musteriye gore fark [OfflineCustomerPrices]'ta.
@DataClassName('OfflineProductRow')
class OfflineProducts extends Table {
  TextColumn get barcode => text()();
  TextColumn get name => text()();
  IntColumn get brandId => integer()();
  TextColumn get brand => text()();
  IntColumn get categoryId => integer()();
  TextColumn get category => text()();
  IntColumn get priceKurus => integer()();
  TextColumn get priceSource => text()();
  IntColumn get basePriceKurus => integer().nullable()();
  IntColumn get vatRate => integer()();
  IntColumn get unitsPerCase => integer().nullable()();
  TextColumn get imageUrl => text().nullable()();
  TextColumn get thumbnailUrl => text().nullable()();

  /// normalizeForSearch uygulanmis ad ve marka.
  TextColumn get nameSearch => text()();
  TextColumn get brandSearch => text()();

  /// Turkce alfabeye gore ad sirasi; esitlemede hesaplanir (SQLite bilmez).
  IntColumn get nameOrder => integer()();

  @override
  Set<Column> get primaryKey => {barcode};
}

@DataClassName('OfflineBrandRow')
class OfflineBrands extends Table {
  IntColumn get id => integer()();
  TextColumn get name => text()();

  /// Sunucudaki siralama.
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('OfflineCategoryRow')
class OfflineCategories extends Table {
  IntColumn get id => integer()();
  TextColumn get name => text()();
  IntColumn get parentId => integer().nullable()();
  IntColumn get sortOrder => integer()();
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Fiyati cihazda bulunan musteriler. Kisisel veri tutulmaz (KVKK): vergi no,
/// telefon ve adres yok.
@DataClassName('OfflineCustomerRow')
class OfflineCustomers extends Table {
  TextColumn get id => text()();
  TextColumn get code => text()();
  TextColumn get name => text()();
  TextColumn get city => text().nullable()();
  IntColumn get position => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Genel fiyattan farkli musteri fiyatlari; onceligi sunucu cozmustur (D-032).
@DataClassName('OfflineCustomerPriceRow')
class OfflineCustomerPrices extends Table {
  TextColumn get customerId => text()();
  TextColumn get barcode => text()();
  IntColumn get priceKurus => integer()();
  TextColumn get priceSource => text()();

  @override
  Set<Column> get primaryKey => {customerId, barcode};
}

/// Tek satir: veriler kimin icin ve ne zaman indirildi.
@DataClassName('OfflineSyncRow')
class OfflineSync extends Table {
  IntColumn get id => integer()();
  IntColumn get userId => integer()();
  DateTimeColumn get syncedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Gonderilmeyi bekleyen siparis (D-051). Cikista silinmez; yalnizca giren
/// kullanicinin oturumunda gorunur ve gonderilir.
@DataClassName('PendingOrderRow')
class PendingOrders extends Table {
  TextColumn get idempotencyKey => text()();
  IntColumn get userId => integer()();
  TextColumn get customerId => text()();
  TextColumn get customerName => text()();
  TextColumn get note => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  /// Kullanicinin gorup onayladigi KDV dahil toplam.
  IntColumn get expectedTotalKurus => integer()();
  TextColumn get status => text()();
  TextColumn get message => text().nullable()();

  /// Fiyat degistiyse sunucunun hesapladigi yeni toplam.
  IntColumn get serverTotalKurus => integer().nullable()();

  /// Istek gitti ama yanit alinamadi: siparis sunucuda acilmis olabilir.
  BoolColumn get maybeSent => boolean()();

  @override
  Set<Column> get primaryKey => {idempotencyKey};
}

@DataClassName('PendingOrderLineRow')
class PendingOrderLines extends Table {
  TextColumn get idempotencyKey => text()();
  IntColumn get position => integer()();
  TextColumn get barcode => text()();
  TextColumn get productName => text()();
  IntColumn get unitsPerCase => integer()();
  IntColumn get quantity => integer()();
  IntColumn get unitPriceKurus => integer()();
  IntColumn get vatRate => integer()();

  @override
  Set<Column> get primaryKey => {idempotencyKey, position};
}

@DriftDatabase(tables: [
  OfflineProducts,
  OfflineBrands,
  OfflineCategories,
  OfflineCustomers,
  OfflineCustomerPrices,
  OfflineSync,
  PendingOrders,
  PendingOrderLines,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;

  /// Indirilen katalog, musteri ve fiyatlar silinir; bekleyen siparisler kalir.
  Future<void> clearOfflineData() => transaction(() async {
        await delete(offlineProducts).go();
        await delete(offlineBrands).go();
        await delete(offlineCategories).go();
        await delete(offlineCustomers).go();
        await delete(offlineCustomerPrices).go();
        await delete(offlineSync).go();
      });
}
