import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/order_line.dart';
import '../domain/pending_order.dart';

/// Bekleyen siparislerin cihazdaki kaydi. Her okuma kullaniciya baglidir.
class PendingOrderStore {
  PendingOrderStore(this._db);

  final AppDatabase _db;

  /// Eskiden yeniye; her degisiklikte yeniden yayinlanir.
  Stream<List<PendingOrder>> watch(int userId) =>
      _query(userId).watch().asyncMap(_withLines);

  Future<List<PendingOrder>> list(int userId) async =>
      _withLines(await _query(userId).get());

  Future<void> add(PendingOrder order) => _db.transaction(() async {
        // Satirlar once: watch() siparisi satirsiz yakalamasin.
        await _db.batch((b) => b.insertAll(_db.pendingOrderLines, [
              for (final (i, l) in order.lines.indexed)
                PendingOrderLinesCompanion.insert(
                  idempotencyKey: order.idempotencyKey,
                  position: i,
                  barcode: l.barcode,
                  productName: l.productName,
                  unitsPerCase: l.unitsPerCase,
                  quantity: l.quantity,
                  unitPriceKurus: l.unitPriceKurus,
                  vatRate: l.vatRate,
                ),
            ]));
        await _db.into(_db.pendingOrders).insert(PendingOrdersCompanion.insert(
              idempotencyKey: order.idempotencyKey,
              userId: order.userId,
              customerId: order.customerId,
              customerName: order.customerName,
              note: Value(order.note),
              createdAt: order.createdAt,
              expectedTotalKurus: order.expectedTotalKurus,
              status: order.status.name,
              message: Value(order.message),
              serverTotalKurus: Value(order.serverTotalKurus),
              maybeSent: order.maybeSent,
            ));
      });

  /// Durum alanlarini yazar; satirlar degismez.
  Future<void> update(PendingOrder order) => (_db.update(_db.pendingOrders)
            ..where((o) => o.idempotencyKey.equals(order.idempotencyKey)))
          .write(PendingOrdersCompanion(
        expectedTotalKurus: Value(order.expectedTotalKurus),
        status: Value(order.status.name),
        message: Value(order.message),
        serverTotalKurus: Value(order.serverTotalKurus),
        maybeSent: Value(order.maybeSent),
      ));

  Future<void> remove(String key) => _db.transaction(() async {
        await (_db.delete(_db.pendingOrders)
              ..where((o) => o.idempotencyKey.equals(key)))
            .go();
        await (_db.delete(_db.pendingOrderLines)
              ..where((l) => l.idempotencyKey.equals(key)))
            .go();
      });

  SimpleSelectStatement<$PendingOrdersTable, PendingOrderRow> _query(
          int userId) =>
      _db.select(_db.pendingOrders)
        ..where((o) => o.userId.equals(userId))
        ..orderBy([
          (o) => OrderingTerm.asc(o.createdAt),
          (o) => OrderingTerm.asc(o.rowId),
        ]);

  Future<List<PendingOrder>> _withLines(List<PendingOrderRow> rows) async {
    final lines = await (_db.select(_db.pendingOrderLines)
          ..where(
              (l) => l.idempotencyKey.isIn(rows.map((o) => o.idempotencyKey)))
          ..orderBy([(l) => OrderingTerm.asc(l.position)]))
        .get();
    return [
      for (final o in rows)
        PendingOrder(
          idempotencyKey: o.idempotencyKey,
          userId: o.userId,
          customerId: o.customerId,
          customerName: o.customerName,
          note: o.note,
          createdAt: o.createdAt,
          expectedTotalKurus: o.expectedTotalKurus,
          status: PendingOrderStatus.values.byName(o.status),
          message: o.message,
          serverTotalKurus: o.serverTotalKurus,
          maybeSent: o.maybeSent,
          lines: [
            for (final l in lines)
              if (l.idempotencyKey == o.idempotencyKey)
                OrderLine(
                  barcode: l.barcode,
                  productName: l.productName,
                  unitsPerCase: l.unitsPerCase,
                  quantity: l.quantity,
                  unitPriceKurus: l.unitPriceKurus,
                  vatRate: l.vatRate,
                ),
          ],
        ),
    ];
  }
}
