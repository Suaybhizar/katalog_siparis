# Değişiklikler

Biçim: [Keep a Changelog](https://keepachangelog.com/tr/1.1.0/). Sürüm numarası `pubspec.yaml` ile aynıdır.

## [Yayımlanmadı]

### Değişti
- Geliştirmede varsayılan artık gerçek API; örnek veri `--dart-define=USE_FAKE_API=true` ile açılır ve ekranda "ÖRNEK VERİ" etiketi görünür

## [0.11.0] - 2027-01-01

### Eklendi
- Kullanıcı ekranında "Sipariş durumunu değiştirebilir" izni (Personel ve Satış Temsilcisi)
- Sipariş geçmişinde izni veren yönetici (bayi görmez)
- İzinsiz Personel ve Satış Temsilcisi kendi girdiği siparişi onaydan önce iptal edebilir

### Değişti
- **Personel artık izinsiz sipariş ilerletemez.** Güncellemeden sonra herkes izinsiz başlar; yönetici, gereken kullanıcılara izni açmalıdır

## [0.10.0] - 2026-12-29

İlk numaralı sürüm; önceki fazların özeti [README](README.md#durum) içinde.

### Eklendi
- Excel olarak indirme: ürünler, fiyat listeleri, siparişler, raporlar ve müşteriler
- Silinen müşteriler ekranı ve kişisel verilerin anonimleştirilmesi (KVKK)
- `create-admin` komutu, yedekleme ve geri yükleme deneme betikleri
- Web uygulamasının API ile aynı adresten sunulması
- Uygulama ikonu ve açılış ekranı

### Değişti
- Android uygulama kimliği `com.suaybhizar.katalogsiparis`: eski deneme sürümü ayrı uygulamadır, kaldırılmalıdır
- Web oturumu HttpOnly çerezle tutulur: web kullanıcıları bir kez yeniden giriş yapar
- Release derleme `https` API adresi ister

### Güvenlik
- Loglara veritabanı hata mesajındaki kişisel veri yazılmaz
- Genel istek sınırı, güvenilir proxy listesi, üretim ayarlarının açılışta denetimi
