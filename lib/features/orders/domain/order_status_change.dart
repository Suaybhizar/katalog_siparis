import 'order_status.dart';

/// Durum gecmisinin bir satiri: kim, ne zaman, hangi durumdan hangisine.
class OrderStatusChange {
  const OrderStatusChange({
    required this.from,
    required this.to,
    required this.changedByName,
    required this.changedAt,
    this.note,
    this.authorizedByName,
  });

  /// Ilk kayitta (siparis olusturuldu) bos.
  final OrderStatus? from;
  final OrderStatus to;
  final String changedByName;
  final DateTime changedAt;
  final String? note;

  /// Gecis yonetici izniyle yapildiysa izni veren (D-057); bayiye bos gelir.
  final String? authorizedByName;
}
