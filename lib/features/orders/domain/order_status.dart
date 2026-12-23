/// Siparis yasam dongusu: Taslak -> Gonderildi -> Onaylandi -> Hazirlaniyor
/// -> Sevk edildi -> Teslim edildi. Teslimden onceki her asamadan Iptal.
/// Gecis kurallari sunucudadir; istemcideki kopyasi: order_workflow.dart.
enum OrderStatus {
  draft('Taslak', 'Taslak'),
  submitted('Gönderildi', 'Gönder'),
  approved('Onaylandı', 'Onayla'),
  preparing('Hazırlanıyor', 'Hazırlamaya başla'),
  shipped('Sevk edildi', 'Sevk et'),
  delivered('Teslim edildi', 'Teslim edildi'),
  cancelled('İptal', 'İptal et');

  const OrderStatus(this.label, this.actionLabel);

  /// Durumun ekrandaki adi.
  final String label;

  /// Bu duruma geciren dugmenin metni ("Onayla", "Sevk et").
  final String actionLabel;

  /// API'deki adi ("Submitted").
  String get apiName => '${name[0].toUpperCase()}${name.substring(1)}';

  static OrderStatus fromApi(String value) => OrderStatus.values.firstWhere(
        (s) => s.apiName == value,
        orElse: () =>
            throw FormatException('Bilinmeyen sipariş durumu: $value'),
      );
}
