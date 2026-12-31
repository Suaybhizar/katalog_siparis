import '../../auth/domain/auth_session.dart';
import '../domain/order.dart';
import '../domain/order_action_exception.dart';
import '../domain/order_line.dart';
import '../domain/order_repository.dart';
import '../domain/order_status.dart';
import '../domain/order_status_change.dart';
import '../domain/order_summary.dart';
import '../domain/price_changed_exception.dart';
import '../domain/order_workflow.dart';

/// Siparisleri bellekte tutar; uygulama kapaninca silinir.
/// Durum gecisleri sunucudaki kurallarin kopyasiyla (OrderWorkflow) denetlenir.
class FakeOrderRepository implements OrderRepository {
  FakeOrderRepository({
    AppUser? Function()? currentUser,
    String? Function(AppUser user)? permissionGrantedBy,
    DateTime Function()? clock,
    Iterable<FakeOrderRecord> initialOrders = const [],
  })  : _currentUser = currentUser ?? (() => null),
        _permissionGrantedBy = permissionGrantedBy ?? ((_) => null),
        _clock = clock ?? DateTime.now {
    _orders.addAll(initialOrders);
  }

  final AppUser? Function() _currentUser;

  /// Siparis durumu iznini veren yoneticinin adi; izin yoksa null (D-057).
  final String? Function(AppUser user) _permissionGrantedBy;
  final DateTime Function() _clock;
  final List<FakeOrderRecord> _orders = [];
  final Map<String, FakeOrderRecord> _byKey = {};
  int _sequence = 0;

  @override
  Future<OrderPage> getOrders(
      {int page = 1, int pageSize = 20, OrderStatus? status}) async {
    final all = _orders.reversed
        .where(_visible)
        .where((r) => status == null || r.order.status == status)
        .map(_view)
        .toList(); // en yeni ustte
    final start = (page - 1) * pageSize;
    final slice = start >= all.length
        ? <Order>[]
        : all.sublist(start, (start + pageSize).clamp(0, all.length));
    return OrderPage(
      items: [for (final o in slice) _summary(o)],
      page: page,
      pageSize: pageSize,
      totalCount: all.length,
    );
  }

  static OrderSummary _summary(Order o) => OrderSummary(
        id: o.id,
        number: o.displayNumber,
        customerId: o.customerId,
        customerName: o.customerName,
        status: o.status,
        createdAt: o.createdAt,
        lineCount: o.lines.length,
        totalQuantity: o.totals.quantity,
        grandTotalKurus: o.grandTotalKurus,
      );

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
    required String idempotencyKey,
    String? note,
    int? expectedTotalKurus,
  }) async {
    final existing = _byKey[idempotencyKey];
    if (existing != null) return _view(existing);
    if (lines.isEmpty) {
      throw ArgumentError('Boş sipariş gönderilemez.');
    }
    final user = _currentUser();
    if (user != null && user.role.isDealer && user.customerId != customerId) {
      throw const OrderActionException(
          'Yalnızca kendi firmanız adına sipariş verebilirsiniz.');
    }
    final total = OrderTotals.of(lines).grossKurus;
    if (expectedTotalKurus != null && expectedTotalKurus != total) {
      throw PriceChangedException(total);
    }
    _sequence++;
    final now = _clock();
    final by = user?.fullName ?? 'Sistem';
    final record = FakeOrderRecord(
      order: Order(
        id: 'S-${_sequence.toString().padLeft(5, '0')}',
        number: 'SP-${now.year}-${_sequence.toString().padLeft(6, '0')}',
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
    _byKey[idempotencyKey] = record;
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
    if (user == null) {
      throw const OrderActionException('Bu işlem için yetkiniz yok.');
    }
    if (!OrderWorkflow.canTransition(from, to)) {
      throw OrderActionException(
          'Sipariş "${from.label}" durumundan "${to.label}" durumuna geçemez.');
    }
    final own = record.createdByUserId == user.id;
    final authorizedBy = OrderWorkflow.isAllowedByRole(user.role,
            createdByUser: own, from: from, to: to)
        ? null
        : _permissionGrantedBy(user);
    if (!OrderWorkflow.isAllowed(user.role,
        createdByUser: own,
        hasPermission: authorizedBy != null,
        from: from,
        to: to)) {
      if (user.role.canHoldOrderPermission) {
        throw const OrderActionException(
            'Sipariş durumunu değiştirme izniniz yok; yöneticinizden izin '
            'isteyin.');
      }
      final tooLate = user.role.isDealer &&
          to == OrderStatus.cancelled &&
          from != OrderStatus.draft;
      throw OrderActionException(tooLate
          ? 'Sipariş onaylandığı için iptal edemezsiniz; firmayla görüşün.'
          : 'Bu işlem için yetkiniz yok.');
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
          authorizedByName: authorizedBy,
        ),
      ],
    );
    return _view(record);
  }

  /// Bayi yalnizca kendi musterisinin siparislerini gorur (sunucuda
  /// OrderAccess). Diger rollerin kapsami sahte modda uygulanmaz.
  bool _visible(FakeOrderRecord record) {
    final user = _currentUser();
    return user == null ||
        !user.role.isDealer ||
        record.order.customerId == user.customerId;
  }

  FakeOrderRecord? _find(String id) {
    for (final record in _orders) {
      if (record.order.id == id && _visible(record)) return record;
    }
    return null;
  }

  /// Izin verilen gecisler, sunucuda oldugu gibi okuyan kullaniciya gore.
  /// Izni verenin adi bayiye gosterilmez.
  Order _view(FakeOrderRecord record) {
    final user = _currentUser();
    return record.order.copyWith(
      history: user != null && user.role.isDealer
          ? [
              for (final h in record.order.history)
                OrderStatusChange(
                    from: h.from,
                    to: h.to,
                    changedByName: h.changedByName,
                    changedAt: h.changedAt,
                    note: h.note),
            ]
          : null,
      allowedTransitions: OrderWorkflow.allowedFor(user?.role,
          createdByUser: user != null && record.createdByUserId == user.id,
          hasPermission: user != null && _permissionGrantedBy(user) != null,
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
