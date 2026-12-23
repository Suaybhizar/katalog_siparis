import 'order_line.dart';
import 'order_status.dart';
import 'order_status_change.dart';

class Order {
  const Order({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.createdAt,
    required this.status,
    required this.lines,
    this.note,
    this.number,
    this.history = const [],
    this.allowedTransitions = const [],
    int? subtotalKurus,
    int? vatKurus,
    int? grandTotalKurus,
    int? discountKurus,
  })  : _subtotalKurus = subtotalKurus,
        _vatKurus = vatKurus,
        _grandTotalKurus = grandTotalKurus,
        _discountKurus = discountKurus;

  // Sunucu toplamlari; yoksa (sahte depo, testler) satirlardan hesaplanir.
  final int? _subtotalKurus;
  final int? _vatKurus;
  final int? _grandTotalKurus;
  final int? _discountKurus;

  /// KDV haric ara toplam (iskonto dusulmus).
  int get subtotalKurus => _subtotalKurus ?? totals.netKurus;
  int get vatKurus => _vatKurus ?? totals.vatKurus;
  int get grandTotalKurus =>
      _grandTotalKurus ?? (_subtotalKurus ?? totals.netKurus) + vatKurus;
  int get discountKurus =>
      _discountKurus ?? lines.fold(0, (sum, l) => sum + l.discountKurus);

  final String id;
  final String customerId;

  /// Musteri adi da kopyalanir: musteri kaydi degisse de siparis okunabilir kalir.
  final String customerName;
  final DateTime createdAt;
  final OrderStatus status;
  final List<OrderLine> lines;
  final String? note;

  /// Okunabilir siparis numarasi (SP-2026-000123). Yoksa [id] gosterilir.
  final String? number;

  /// Durum gecmisi, eskiden yeniye.
  final List<OrderStatusChange> history;

  /// Oturumdaki kullanicinin simdi yapabilecegi gecisler (dugmeler).
  /// Sunucu hesaplar; arayuz yalnizca gosterir.
  final List<OrderStatus> allowedTransitions;

  String get displayNumber => number ?? id;

  OrderTotals get totals => OrderTotals.of(lines);

  Order copyWith({
    OrderStatus? status,
    List<OrderStatusChange>? history,
    List<OrderStatus>? allowedTransitions,
  }) =>
      Order(
        id: id,
        customerId: customerId,
        customerName: customerName,
        createdAt: createdAt,
        status: status ?? this.status,
        lines: lines,
        note: note,
        number: number,
        history: history ?? this.history,
        allowedTransitions: allowedTransitions ?? this.allowedTransitions,
        subtotalKurus: _subtotalKurus,
        vatKurus: _vatKurus,
        grandTotalKurus: _grandTotalKurus,
        discountKurus: _discountKurus,
      );
}
