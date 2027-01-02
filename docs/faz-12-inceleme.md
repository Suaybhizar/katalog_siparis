# Faz 12 kod incelemesi

Ölçüt: OWASP ASVS 5.0, OWASP API Security Top 10 (2023), OWASP MASVS. Bu bir iç incelemedir; bağımsız sızma testi veya sertifika yerine geçmez.
Üretilen dosyalar (EF migration'ları, `app_database.g.dart`) okunmadı. Önem: **Yüksek** (yetkisiz erişim veya veri sızıntısı), **Orta**, **Düşük**.

## 1. Backend (`backend/src`, 172 dosya; `backend/scripts`)

Planla kapatılan bulgular (B1-B8, B10) için bkz. [faz-12-plan.md](faz-12-plan.md). İnceleme sırasında ek olarak bulunanlar:

| # | Bulgu | Önem | Sonuç | Kanıt |
|---|---|---|---|---|
| I1 | Yüklenen ürün görseli değiştirilmeden herkese açık yayınlanıyordu; telefon fotoğrafındaki konum, cihaz ve tarih bilgisi dosyada kalıyordu | Orta (KVKK) | Düzeltildi: `ImageMetadata` bu bilgileri piksele dokunmadan çıkarır, yön ve renk profili kalır | `ImageMetadataTests`, `ProductImageTests` |
| I2 | Çok büyük sayfa numarası `int` sınırını aşıp 500 hatası veriyordu | Düşük | Düzeltildi: sayfa en fazla 1.000.000, aşan 400 alır | `CatalogTests`, `OrderListTests`, `ProductAdminTests` |
| I3 | Raporda takvimin uç tarihleri (ör. 9999-12-31) 500 hatası veriyordu | Düşük | Düzeltildi: 1900-9000 dışı 400 alır | `ReportsTests` |
| I4 | Ürünün genel fiyatında üst sınır yoktu; sipariş toplamı veritabanı sütununa sığmayabilirdi | Düşük | Düzeltildi: liste fiyatıyla aynı sınır (1.000.000) | `RegistrationValidatorTests` |
| I5 | Ürün, müşteri ve kullanıcı eklenirken denetim kaydı ayrı işlemde yazılıyordu; hata olursa izsiz kayıt kalırdı | Orta | Düzeltildi: tek işlem | `AuditAtomicityTests` |
| I6 | Kullanıcı pasif yapılırken oturumlar ayrı işlemde kapatılıyordu | Düşük | Düzeltildi: aynı kaydetmede kapanır | `UsersTests` |
| I7 | Geri getirilen kaydın denetim satırında IP yoktu | Düşük | Düzeltildi | – |
| I8 | Adresteki `%0A` çözülüp loga yazılıyordu; girişsiz biri log dosyasına sahte satır ekleyebilirdi (CodeQL buldu) | Orta | Düzeltildi: `LogLineBreakEnricher` bütün log alanlarını temizler | `LogPrivacyTests` |

Sorun bulunmayan konular:
- **SQL enjeksiyonu:** ham SQL yok, `SourceRulesTests` yenisini engeller. Aramalar parametreli, LIKE karakterleri kaçışlı.
- **Nesne bazlı yetki:** müşteri `CustomerAccess`, sipariş `OrderAccess` ile sorguda daraltılıyor; raporlar ve Excel de aynı yoldan geçiyor. Görünmeyen kayıt 404 alıyor.
- **Mass assignment:** girdiler ayrı kayıt türleri; fiyat ve toplam istemciden alınmıyor.
- **Dosya yükleme:** imza, uzantı, tür ve boyut denetleniyor; Excel'de açılmış boyut sınırı var, formül çalışmıyor ve yazılmıyor.
- **Para:** `decimal`, satır bazında `AwayFromZero`.

Bilinen sınırlar:
- I1 geriye dönük değildir: önceden yüklenmiş görseller yeniden yüklenirse temizlenir. Yapısı bozuk, çözülemeyen dosya olduğu gibi kalır.
- Aktarım ve görsel kilitleri süreç içidir; sunucu tek örnek çalıştırılmalıdır.

.NET güvenlik analizörlerinin tamamı açıldı (`AnalysisModeSecurity=All`, uyarı = hata); bulgu çıkmadı.

Betikler (`backend/scripts`): değerler parametreli, veritabanı adı köşeli parantezle kaçışlı; silme yalnızca betiğin kendi adlandırdığı yedeklerle sınırlı. Sorun bulunmadı.

## 2. Flutter (`lib/`, `android/`, `web/`)

| # | Bulgu | Önem | Sonuç | Kanıt |
|---|---|---|---|---|
| F1 | Sipariş yanıtsız kalıp ardından fiyatlar yenilenirse tekrar deneme yeni anahtarla gidiyordu; aynı sipariş iki kez açılabilirdi | Yüksek (veri bütünlüğü) | Düzeltildi: anahtar, gönderim başarılı olana veya sepet değişene kadar korunur | `order_submit_test` |
| F2 | Gönderim sürerken başka kullanıcı girerse onun sepeti siliniyordu | Orta | Düzeltildi: kullanıcı gönderimden önce sabitlenir | `order_submit_test` |
| F3 | Dört listede sonraki sayfa hata verince istek durmadan yineleniyordu; sunucuya gereksiz yük | Orta | Düzeltildi: bir kez denenir, sonra "Tekrar dene" | `load_more_error_test` |
| F4 | Çıkıştan sonra arama metni (müşteri adı, vergi no olabilir) sonraki kullanıcıya kalıyordu | Düşük (KVKK) | Düzeltildi | `widget_test` |
| F5 | Sipariş notu fiyat yenilenince kayboluyor, reddedilen sipariş sepete alınınca taşınmıyor, uzun not sunucuda reddediliyordu | Düşük | Düzeltildi: not korunur, 1000 karakterle sınırlı | `order_submit_test`, `pending_orders_test` |
| F6 | Altı renk çifti WCAG AA kontrastının (4,5:1) altındaydı | Düşük | Düzeltildi | `theme_contrast_test` |
| F7 | Miktar, sepete ekle ve barkod kopyalama düğmeleri 48 dp'den küçüktü | Düşük | Düzeltildi | `tap_target_test` (kopyalama düğmesi hariç) |
| F8 | Büyük harfe çevirme Türkçe değildi ("ipek" → "IPEK") | Düşük | Düzeltildi | `turkish_text_test` |
| F9 | Ekrandaki KDV dahil fiyat iki kez ondalıklı bölmeyle hesaplanıyordu | Düşük | Düzeltildi: kuruşla tam sayı hesabı | Mevcut fiyat testleri |
| F10 | Sipariş ayrıntısı hata verince yeniden deneme yoktu; şifre sıfırlama metni eski davranışı anlatıyordu | Düşük | Düzeltildi | – |

Sorun bulunmayan konular:
- **Belirteç saklama:** Android'de `flutter_secure_storage`, web'de HttpOnly çerez; log veya adres satırına yazılmıyor.
- **Ağ:** üretimde düz HTTP kapalı; güncelleme istekleri ayrı istemciyle, oturum belirteci olmadan gidiyor.
- **Gizli değer:** uygulamada gömülü anahtar yok. Sunucu adresi APK'dan okunabilir; gizli sayılmaz.
- **Cihazdaki veri:** kullanıcıya göre ayrılıyor, yedeklemeye girmiyor.

Dart analizinde `strict-casts`, `strict-inference`, `strict-raw-types` ile `unawaited_futures`, `cancel_subscriptions`, `close_sinks` açıldı; bulgu kalmadı.

## 3. CodeQL (GitHub, 2027-01-02)

| Uyarı | Değerlendirme |
|---|---|
| `cs/log-forging` (`GlobalExceptionHandler`) | Gerçek açık; I8 olarak düzeltildi |
| `cs/insecure-sql-connection` (2, test projesi) | Yalnızca testlerin yerel veritabanı bağlantısı; üretimde şifreleme `ConnectionSecurity` ile zorunlu |
| `cs/exposure-of-sensitive-information` (`DevelopmentSeeder`) | Yalnızca geliştirmede, sabit örnek e-postalar (`@katalog.local`) |
