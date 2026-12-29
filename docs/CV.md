# CV metni

## Kısa (tek madde)

**Katalog ve Sipariş Uygulaması** — Flutter, ASP.NET Core 10, SQL Server
Kozmetik toptancısı için Android ve web'de çalışan katalog, müşteriye özel fiyat ve sipariş sistemi. Dört rol, çevrimdışı sipariş, Excel aktarımı ve raporlar; CI'da çalışan 1.500'den fazla otomatik test.

## Uzun

**Katalog ve Sipariş Uygulaması** (kişisel proje, aile şirketi için) · github.com/Suaybhizar/katalog_siparis

- Tek Flutter koduyla telefon, tablet ve web istemcisi; Clean Architecture ile ASP.NET Core 10 API ve SQL Server.
- Müşteriye göre fiyat, KDV ve sipariş toplamı yalnızca sunucuda hesaplanır; idempotency anahtarı sayesinde çift gönderimde tek sipariş oluşur.
- İnternet yokken katalog açılır, sipariş cihazda sıraya girer; bağlantı gelince bir kez gönderilir, fiyat değiştiyse kullanıcıya sorulur.
- JWT ve rotasyonlu yenileme anahtarı, web'de HttpOnly çerez, nesne bazlı yetki, istek sınırı; OWASP API Top 10'a göre iç denetim raporu.
- KVKK: kişisel veriye erişim kaydı, veri içermeyen loglar, anonimleştirme.
- Excel ile hata raporlu toplu ürün ve fiyat aktarımı, Excel'e dışa aktarma, kamerayla barkod okuma.
- 860'tan fazla backend, 680'den fazla Flutter testi; GitHub Actions'ta analiz, test, release derlemesi ve paket güvenlik taraması.

## English

**Wholesale Catalog & Ordering App** — Flutter, ASP.NET Core 10, SQL Server
Android and web app for a cosmetics wholesaler with customer-specific pricing, four user roles, offline ordering, Excel import/export and sales reports. Server-side pricing, idempotent order submission, object-level authorization, and 1,500+ automated tests in CI.

## Görüşmede anlatılacaklar

| Soru | Kısa cevap | Karar |
|---|---|---|
| Aynı sipariş iki kez gönderilirse? | Kullanıcıya bağlı idempotency anahtarı ve benzersiz indeks | D-040 |
| Çevrimdışıyken fiyat değişirse? | Sunucu, kullanıcının gördüğü toplamı karşılaştırır; farklıysa sipariş açmaz | D-051 |
| Bayi başkasının fiyatını görebilir mi? | Kapsam sorgunun içindedir, ekranda gizleme değildir | D-036 |
| Web'de token nerede? | Erişim anahtarı bellekte, yenileme anahtarı HttpOnly çerezde | D-054 |
| Silinen müşterinin verisi? | Anonimleştirilir; sipariş tutarları ve raporlar değişmez | D-053 |

"Şirkette kullanılıyor" ifadesini yalnızca canlıya alındıktan sonra ekleyin.
