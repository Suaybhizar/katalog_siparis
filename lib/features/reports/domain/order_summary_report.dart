import '../../orders/domain/order_status.dart';

/// Sipariş özeti raporu: tarih aralığında Istanbul gününe göre sipariş
/// sayısı ve KDV dahil toplam (kuruş). Günler ve toplamlar iptalleri içermez;
/// [byStatus] iptaller dahil durum dağılımıdır (D-045). Yalnızca siparişi
/// olan günler ve durumlar bulunur. Günler `DateTime.utc(y, m, d)`.
class OrderSummaryReport {
  const OrderSummaryReport({
    required this.from,
    required this.to,
    required this.days,
    required this.totalOrderCount,
    required this.totalGrandTotalKurus,
    this.byStatus = const [],
    this.months = const [],
  });

  final DateTime from;
  final DateTime to;
  final List<DailyOrderTotal> days;
  final int totalOrderCount;
  final int totalGrandTotalKurus;

  /// Akış sırasıyla.
  final List<StatusOrderTotal> byStatus;

  /// [days]'in aylık toplamı; yalnızca siparişi olan aylar.
  final List<MonthlyOrderTotal> months;
}

class MonthlyOrderTotal {
  const MonthlyOrderTotal({
    required this.month,
    required this.orderCount,
    required this.grandTotalKurus,
  });

  /// Ayın ilk günü, `DateTime.utc(y, m)`.
  final DateTime month;
  final int orderCount;
  final int grandTotalKurus;
}

class StatusOrderTotal {
  const StatusOrderTotal({
    required this.status,
    required this.orderCount,
    required this.grandTotalKurus,
  });

  final OrderStatus status;
  final int orderCount;
  final int grandTotalKurus;
}

class DailyOrderTotal {
  const DailyOrderTotal({
    required this.day,
    required this.orderCount,
    required this.grandTotalKurus,
  });

  final DateTime day;
  final int orderCount;
  final int grandTotalKurus;
}

/// Rapor tarih aralığı: Istanbul günleri, iki uç dahil.
class ReportDateRange {
  ReportDateRange({required DateTime from, required DateTime to})
      : from = DateTime.utc(from.year, from.month, from.day),
        to = DateTime.utc(to.year, to.month, to.day);

  /// Sunucudaki sınırla aynı (OrderSummaryReport.MaxDays).
  static const maxDays = 366;

  final DateTime from;
  final DateTime to;

  int get dayCount => to.difference(from).inDays + 1;

  /// Geçersizse kullanıcıya gösterilecek metin; geçerliyse null.
  String? get error {
    if (to.isBefore(from)) return 'Bitiş tarihi başlangıçtan önce olamaz.';
    if (dayCount > maxDays) {
      return 'Tarih aralığı en fazla $maxDays gün olabilir.';
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is ReportDateRange && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);
}
