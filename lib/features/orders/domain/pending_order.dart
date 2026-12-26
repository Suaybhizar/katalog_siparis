import 'order_line.dart';

enum PendingOrderStatus {
  /// Baglanti gelince kendiliginden gonderilir.
  waiting,

  /// Fiyat degisti; kullanici yeni toplami onaylamali.
  priceChanged,

  /// Sunucu reddetti (or. urun satistan kalkti); kullanici duzeltmeli.
  rejected,
}

/// Cihazda gonderilmeyi bekleyen siparis (D-051).
class PendingOrder {
  const PendingOrder({
    required this.idempotencyKey,
    required this.userId,
    required this.customerId,
    required this.customerName,
    required this.createdAt,
    required this.lines,
    required this.expectedTotalKurus,
    this.note,
    this.status = PendingOrderStatus.waiting,
    this.message,
    this.serverTotalKurus,
    this.maybeSent = false,
  });

  /// Her denemede aynidir: yanit kaybolsa da ikinci siparis acilmaz.
  final String idempotencyKey;
  final int userId;
  final String customerId;
  final String customerName;
  final String? note;
  final DateTime createdAt;
  final List<OrderLine> lines;

  /// Kullanicinin gorup onayladigi KDV dahil toplam.
  final int expectedTotalKurus;
  final PendingOrderStatus status;

  /// Sunucunun ret nedeni.
  final String? message;

  /// Fiyat degistiyse yeni toplam.
  final int? serverTotalKurus;

  /// Istek gitti ama kesin yanit gelmedi; siparis acilmis olabilir.
  final bool maybeSent;

  bool get needsAction => status != PendingOrderStatus.waiting;

  /// Acilmis olabilecek siparis silinirse kullanici iptal ettigini sanirdi.
  bool get canDelete => !maybeSent;

  int get quantity => lines.fold(0, (sum, l) => sum + l.quantity);

  PendingOrder copyWith({
    PendingOrderStatus? status,
    int? expectedTotalKurus,
    bool? maybeSent,
    String? Function()? message,
    int? Function()? serverTotalKurus,
  }) =>
      PendingOrder(
        idempotencyKey: idempotencyKey,
        userId: userId,
        customerId: customerId,
        customerName: customerName,
        createdAt: createdAt,
        lines: lines,
        note: note,
        expectedTotalKurus: expectedTotalKurus ?? this.expectedTotalKurus,
        status: status ?? this.status,
        maybeSent: maybeSent ?? this.maybeSent,
        message: message == null ? this.message : message(),
        serverTotalKurus: serverTotalKurus == null
            ? this.serverTotalKurus
            : serverTotalKurus(),
      );
}
