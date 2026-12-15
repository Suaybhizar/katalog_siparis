/// Siparis yasam dongusu: Taslak -> Gonderildi -> Onaylandi -> Hazirlaniyor
/// -> Sevk edildi -> Teslim edildi. Her asamadan Iptal'e gecilebilir.
enum OrderStatus {
  draft('Taslak'),
  submitted('Gönderildi'),
  approved('Onaylandı'),
  preparing('Hazırlanıyor'),
  shipped('Sevk edildi'),
  delivered('Teslim edildi'),
  cancelled('İptal');

  const OrderStatus(this.label);
  final String label;
}
