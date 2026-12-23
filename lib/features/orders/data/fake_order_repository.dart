import '../../auth/domain/auth_session.dart';
import '../domain/order.dart';
import '../domain/order_action_exception.dart';
import '../domain/order_line.dart';
import '../domain/order_repository.dart';
import '../domain/order_status.dart';
import '../domain/order_status_change.dart';
import '../domain/order_workflow.dart';

/// Siparisleri bellekte tutar; uygulama kapaninca silinir.
/// Durum gecisleri sunucudaki kurallarin kopyasiyla (OrderWorkflow) denetlenir.
class FakeOrderRepository implements OrderRepository {
  FakeOrderRepository({
    AppUser? Function()? currentUser,
    DateTime Function()? clock,
    Iterable<FakeOrderRecord> initialOrders = const [],
  })  : _currentUser = currentUser ?? (() => null),
        _clock = clock ?? DateTime.now {
    _orders.addAll(initialOrders);
  }

  final AppUser? Function() _currentUser;
  final DateTime Function() _clock;
  final List<FakeOrderRecord> _orders = [];
  int _sequence = 0;

  @override
  Future<List<Order>> getOrders() async =>
      List.unmodifiable(_orders.reversed.map(_view)); // en yeni ustte

  @override
  Future<Order?> getOrder(String id) async {
    final record = _find(id);
    return record == null ? null : _view(record);
  }

  @override
  Future<Order> submitOrder({
    required String customerId,
    required String customerName,
    required List<OrderLine> lines,
    String? note,
  }) async {
    if (lines.isEmpty) {
      throw ArgumentError('Boş sipariş gönderilemez.');
    }
    _sequence++;
    final now = _clock();
    final user = _currentUser();
    final by = user?.fullName ?? 'Sistem';
    final record = FakeOrderRecord(
      order: Order(
        id: 'S-${_sequence.toString().padLeft(5, '0')}',
        customerId: customerId,
        customerName: customerName,
        createdAt: now,
        status: OrderStatus.submitted,
        lines: List.unmodifiable(lines),
        note: note,
        history: [
          OrderStatusChange(
              from: null,
              to: OrderStatus.draft,
              changedByName: by,
              changedAt: now),
          OrderStatusChange(
              from: OrderStatus.draft,
              to: OrderStatus.submitted,
              changedByName: by,
              changedAt: now),
        ],
      ),
      createdByUserId: user?.id,
    );
    _orders.add(record);
    return _view(record);
  }

  @override
  Future<Order> changeStatus(String id, OrderStatus to, {String? note}) async {
    final record = _find(id);
    if (record == null) {
      throw const OrderActionException('Sipariş bulunamadı.');
    }
    final user = _currentUser();
    final from = record.order.status;
    if (user == null || user.role.isDealer) {
      throw const OrderActionException('Bu işlem için yetkiniz yok.');
    }
    if (!OrderWorkflow.canTransition(from, to)) {
      throw OrderActionException(
          'Sipariş "${from.label}" durumundan "${to.label}" durumuna geçemez.');
    }
    if (!OrderWorkflow.isAllowed(user.role,
        createdByUser: record.createdByUserId == user.id, from: from, to: to)) {
      throw const OrderActionException('Bu işlem için yetkiniz yok.');
    }
    final trimmed = note?.trim();
    record.order = record.order.copyWith(
      status: to,
      history: [
        ...record.order.history,
        OrderStatusChange(
          from: from,
          to: to,
          changedByName: user.fullName,
          changedAt: _clock(),
          note: (trimmed?.isEmpty ?? true) ? null : trimmed,
        ),
      ],
    );
    return _view(record);
  }

  FakeOrderRecord? _find(String id) {
    for (final record in _orders) {
      if (record.order.id == id) return record;
    }
    return null;
  }

  /// Izin verilen gecisler, sunucuda oldugu gibi okuyan kullaniciya gore.
  Order _view(FakeOrderRecord record) {
    final user = _currentUser();
    return record.order.copyWith(
      allowedTransitions: OrderWorkflow.allowedFor(user?.role,
          createdByUser: user != null && record.createdByUserId == user.id,
          from: record.order.status),
    );
  }
}

/// Sahte depodaki kayit: siparis + olusturan kullanici (sahiplik kurali icin).
class FakeOrderRecord {
  FakeOrderRecord({required this.order, this.createdByUserId});

  Order order;
  final int? createdByUserId;
}
