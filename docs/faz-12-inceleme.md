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
