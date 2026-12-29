# Faz 9 planı: Raporlar ve grafikler

**Tarih:** 2026-12-29 · Onaydan sonra ilk iş: bu plan `docs/faz-9-plan.md` olarak yazılır, biten görevin satırına ✅ konur.

## Özet
- **Sonuç:** Yönetim'de üç rapor olur: Sipariş özeti (günlük/aylık grafik eklenir), Müşteri satışları, En çok satanlar.
- **Backend:** Mevcut uca aylık toplamlar, iki yeni okuma ucu. Migration yok.
- **Yeni paket yok.** Grafikler iki küçük ortak widget ile çizilir.

**Çelişki (CLAUDE.md §6 ve PROGRESS "Sıradaki adım"):** Faz 7 ve 8'in gerçek telefonda, Faz 6'nın elle denemesi bekliyor; PROGRESS Faz 9'u "telefon denemelerinden sonra" diyor. Bu planı onaylamak, o denemeler açıkken Faz 9'a başlamak demektir. Faz 7 "tamamlandı" yazılmaz.

## Context
Sipariş özeti 2026-12-23'te öne alındı (D-042, D-045): gün gün tablo ve durum dağılımı var, grafik yok. Hangi müşterinin ne kadar aldığı ve hangi ürünün sattığı hiçbir ekranda görünmüyor.

**Bitti tanımı:** Günlük/aylık sipariş, müşteri bazlı satış, en çok satanlar; yönetici panelinde grafikler.

### Kullanıcı kararları (2026-12-29)
- Yeni raporları Admin ve Personel görür.
- Satış = iptal dışındaki tüm siparişler (onay bekleyenler dahil), sipariş özetiyle aynı.
- En çok satanlar varsayılan olarak tutara göre sıralanır; adete geçilebilir.
- Excel indirme bu fazda yok.

## Tasarım

### Backend (`Application/Reports/`, `ReportsController`)
Ortak kurallar: `StaffOrAdmin` politikası, `OrderAccess.Scope`, Istanbul günü, iki uç dahil, en fazla 366 gün, para metin (D-030). Tarih doğrulaması ve UTC sınırları `ReportService` içinde tek yardımcıya çıkarılır.

1. **`GET /reports/order-summary`**: yanıta `months` eklenir (ayın ilk günü, sipariş sayısı, KDV dahil toplam). Mevcut alanlar değişmez. `OrderSummaryReport.Build` aynı satırlardan hesaplar.
2. **`GET /reports/customer-sales?from&to&limit`**: müşteri kimliği, kod, unvan, sipariş sayısı, KDV hariç ve KDV dahil tutar. KDV dahil tutara göre azalan.
3. **`GET /reports/top-products?from&to&sort=amount|quantity&limit`**: ürün kimliği, barkod, ad, adet, KDV hariç tutar (`LineTotalExVat`, iskonto düşülmüş), kaç siparişte geçtiği.

- `limit` 1-100, varsayılan 20. Yanıtta aralığın **tamamının** toplamı ve toplam müşteri/ürün sayısı da döner.
- Aralık UTC'ye çevrildiği için gruplama bu iki uçta SQL'de yapılır; sipariş satırları belleğe alınmaz. Eşitlikte sıra kimliğe göre sabittir.
- Müşteri ve ürüne göre gruplama kimlikle yapılır, adlar sonra `IgnoreQueryFilters()` ile okunur (`OrderService.cs:72` deseni). Yoksa silinmiş müşteri veya ürünün satışı rapordan düşer ve toplamlar tutmaz.

### Flutter (`lib/features/reports/`)
- **Grafik widget'ları** (`presentation/widgets/`): dikey çubuk grafik (zaman) ve yatay çubuklu sıralama satırı. Çubuk boyu yalnızca çizim içindir, tutarlar kuruş `int` kalır.
  Paket eklenmez: iki basit çubuk türü yeterli, uygulama `material_ui` kullandığı için dış grafik paketi uyum riski taşır.
- Boş günler ve aylar grafikte 0 olarak görünür, yer atlanmaz. Çubuğa dokununca tarih, sayı ve tutar yazar. Tablo grafiğin altında kalır; ekran okuyucu için `Semantics` etiketi vardır.
- **Sipariş özeti:** "Günlük / Aylık" seçimi grafiği ve tabloyu birlikte değiştirir; "Son 12 ay" hazır aralığı eklenir. Uzun günlük aralıkta grafik yatay kayar.
- **Müşteri satışları** ve **En çok satanlar:** aralık seçici, toplam, ilk 20 kayıt; "İlk 100'ü göster". Listede olmayanlar "Diğer" satırında toplanır, böylece liste genel toplamı tutar.
- `_RangePicker` ortak widget'a taşınır (aralık + `onChanged`); üç ekran da kullanır.
- Yönlendirme koruması `/admin/reports/` önekini zaten Personele açıyor (`auth_redirect.dart:40`). Yönetim sekmesine dokununca üç rapor da yenilenir (`app_shell.dart:105`).

## Görevler

| # | Görev | Katman | Dosyalar | Kim yapar | Bağımlı | Doğrulama |
|---|---|---|---|---|---|---|
| 1 ✅ | Ortak aralık yardımcısı, `months`, müşteri ve ürün sorguları (kapsam, iptal ve silinmiş kayıt kuralı) | Application | `Reports/ReportService.cs`, `OrderSummaryReport.cs`, yeni `SalesReports.cs` | Ana | - | Birim: ay sınırı (31'i 21:00 UTC → sonraki ay), aylar toplamı = günler toplamı |
| 2 ✅ | İki controller ucu, `limit`/`sort` doğrulaması, entegrasyon testleri | Api, test | `ReportsController.cs`, `ReportsTests.cs` | backend-yazici | 1 | 200, 400, 401, 403; aşağıdaki toplam eşitliği testi |
| 3 ✅ | Domain modelleri, repository arayüzü, Fake + Api, sağlayıcılar | reports | `domain/`, `data/`, `application/` | Ana + /yeni-ozellik | 2 | `report_data_test.dart` |
| 4 ✅ | Grafik widget'ları, ortak aralık seçici | presentation | `presentation/widgets/` | Ana (`dataviz` yönergesiyle) | 3 | Kontrast, 1 ve 366 çubuk, sıfır değer |
| 5 ✅ | Sipariş özetine grafik ve Günlük/Aylık | presentation | `order_summary_screen.dart` | Ana | 4 | Mevcut testler değişmeden geçer |
| 6 ✅ | İki yeni ekran, rotalar, Yönetim kartları, sekme yenilemesi | presentation, core | `customer_sales_screen.dart`, `top_products_screen.dart`, `app_router.dart`, `app_shell.dart`, `admin_home_screen.dart` | Ana + /yeni-ozellik | 4 | `flutter analyze` |
| 7 ✅ | Widget testleri | test | `test/features/reports/`, `admin_home_screen_test.dart` | test-yazici | 5, 6 | Yükleme, boş, hata, sıralama; 400 ve 1280 px, yazı ölçeği 2.0 |
| 8 ✅ | Uyarılar, `/kontrol`, belgeler (D-052, PROGRESS, README) | hepsi | `docs/`, `README.md` | analiz-duzeltici, Ana | 7 | Aşağıdaki kapanış |

Görevler tek tek yapılır. Her birinin sonunda commit mesajı önerilir; onaysız commit atılmaz.

## Doğrulama
1. **Otomatik:** `dotnet build`, `dotnet test`, `flutter analyze`, `flutter test`.
2. **Toplam eşitliği (entegrasyon):** aynı aralıkta müşteri satışlarının KDV dahil toplamı = sipariş özetinin genel toplamı; ürünlerin KDV hariç toplamı = müşterilerin KDV hariç toplamı. İptal hariç, silinmiş müşteri ve ürün dahil.
   Ortak test veritabanı nedeniyle `ReportsTests`'teki uzak ve rastgele gün yöntemi kullanılır.
3. **"Grafikler yönetici panelinde" (Chrome + API):** Admin ve Personel ile üç rapor açılır; bir sipariş iptal edilip yenilenince üçünden de düşer. Temsilci ve Bayi giremez.

## Güvenlik (Bölüm 8)
- Her uçta rol politikası ve sorguda `OrderAccess`; Temsilci ve Bayi 403 alır (testli).
- `limit` en fazla 100, aralık en fazla 366 gün; `sort` yalnızca iki sabit değer. Ham SQL yok.
- KVKK: müşteriden yalnızca kod ve unvan döner; telefon, adres ve vergi no dönmez. Loglara müşteri adı yazılmaz.

## Kapsam dışı ve bilinen sınırlar
- Excel/PDF indirme, temsilci ve marka/kategori raporu, dönem karşılaştırma, Temsilci ve Bayi için rapor, çevrimdışı rapor.
- 100'den sonraki müşteri ve ürünler tek tek listelenmez, "Diğer" satırında toplanır.
- Ürün adı güncel addır; siparişteki kopya ad sonradan değişmiş olabilir.
