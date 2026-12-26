import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:katalog_siparis/core/database/app_database.dart';

void main() {
  test('cikista katalog verisi silinir, bekleyen siparis kalir', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.into(db.offlineBrands).insert(OfflineBrandsCompanion.insert(
        id: const Value(1), name: 'Marka', position: 0));
    await db.into(db.offlineSync).insert(OfflineSyncCompanion.insert(
        id: const Value(1), userId: 3, syncedAt: DateTime.utc(2026)));
    await db.into(db.pendingOrders).insert(PendingOrdersCompanion.insert(
          idempotencyKey: 'anahtar-1',
          userId: 3,
          customerId: '1',
          customerName: 'Müşteri',
          createdAt: DateTime.utc(2026),
          expectedTotalKurus: 100,
          status: 'waiting',
          maybeSent: false,
        ));

    await db.clearOfflineData();

    expect(await db.select(db.offlineBrands).get(), isEmpty);
    expect(await db.select(db.offlineSync).get(), isEmpty);
    expect(await db.select(db.pendingOrders).get(), hasLength(1));
  });
}
