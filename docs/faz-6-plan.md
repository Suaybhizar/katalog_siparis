# Faz 6 planı — Yönetim ekranları, Excel aktarımı, küçük görsel

**Tarih:** 2026-12-24 · Onaydan sonra ilk iş: bu plan `docs/faz-6-plan.md` olarak yazılır; biten görevin satırına ✅ konur.

## Context
Görsel yükleme bitti (D-041). Ürün ekleme servisi var ama hiçbir API ucuna bağlı değil: ürün, marka ve kategori bugün
yalnızca seed ile geliyor, kullanıcılar Swagger'dan ekleniyor (D-027). Bu faz sonunda yönetici bunların hepsini uygulamadan
yönetir, ürün ve fiyatları Excel ile toplu aktarır.

**Bitti tanımı (CLAUDE.md §6):** Hatalı satırlı Excel'de rapor üretiliyor, geçerli satırlar aktarılıyor.

### Kullanıcı kararları (2026-12-24)
- Hazır Excel listesi yok: uygulama şablon indirir. Fiyatlar KDV hariç.
- Kayıtlı barkod: ürün **güncellenir**, denetim kaydına yazılır.
- Bilinmeyen marka veya kategori: **satır hata sayılır**, otomatik kayıt açılmaz.
- Kapsama kullanıcı yönetimi, marka/kategori yönetimi ve küçük boyutlu görsel dahil.

## Tasarım

**Excel biçimi (yalnızca `.xlsx`, ilk sayfa, 1. satır başlık)**
- Ürün: Barkod, Ürün Adı, Marka, Kategori, Birim, Koli İçi Adet, KDV Oranı, Fiyat (KDV hariç). Hepsi zorunlu.
- Fiyat: Barkod, Fiyat. Hedef fiyat listesi ekranda seçilir. Genel fiyat ürün Excel'iyle değişir.
- Sütunlar başlık adıyla bulunur, sıra önemsizdir. Eksik başlık varsa dosyanın tamamı 400 alır, hiçbir satır yazılmaz.

**Satır kuralları**
- Her satır ayrı kaydedilir: hatalı satır diğerlerini durdurmaz. Boş satır atlanır.
- Aynı barkod dosyada tekrar ederse ilki işlenir, sonrakiler hata olur.
- Barkod metin veya sayı olabilir. 13 haneliyse EAN-13 kontrol hanesi doğrulanır (D-023); başka uzunlukta yalnızca rakam şartı aranır.
- Silinmiş ürün geri getirilir (D-024). Güncellemede aktiflik ve görsel korunur; yeni ürün aktif açılır.
- Marka/kategori adı `tr-TR` ile büyük/küçük harf ve fazla boşluk duyarsız eşleşir. Aynı ad iki üst kategoride varsa
  `Üst > Alt` yazılması istenir.
- Fiyat: sayı hücresi veya `1.234,56`, `89,90`, `89.90`. Belirsiz `1.234` metni tahmin edilmez, hata olur. 2 haneden fazla ondalık hata olur.
- KDV: tam sayı, 0–100. Yüzde biçimli hücre (0,20 → %20) doğru çevrilir.
- Formüllü hücrede Excel'in kayıtlı sonucu okunur; formül sunucuda çalıştırılmaz.

**Aktarım işi**
- İstek içinde çalışır; aynı anda tek aktarım (ikincisi 409). En fazla 5.000 satır.
- `ImportJob` durumu Processing → Completed / CompletedWithErrors / Failed. Yarıda kesilirse Failed olur ve o ana kadarki sayılar yazılır.
- `ErrorReport` JSON'u: eklenen, güncellenen, geri getirilen sayıları, hedef liste ve hatalar (satır no, barkod, sütun, mesaj).
  Yeni sütun gerekmez.
- Hata raporu Excel olarak iner: hatalı satırların özgün değerleri + "Hata" sütunu; düzeltilip yeniden yüklenebilir.

**API (hepsi AdminOnly)**

| Uç | İş |
|---|---|
| `GET/POST /admin/products`, `GET/PUT/DELETE /admin/products/{id}` | Pasifler dahil liste, ekle, düzenle, soft delete. Barkod değişmez. `rowVersion` zorunlu. |
| `POST/PUT/DELETE /brands`, `/categories` | Mevcut GET uçları aynen kalır. Kullanılan kayıt silinemez (409, silinmiş ürünler de sayılır). Kategori kendi altına taşınamaz. |
| `POST /imports/products`, `POST /imports/prices` | Dosya yükleme; sonuç özeti döner. |
| `GET /imports`, `/imports/{id}`, `/imports/{id}/errors.xlsx`, `/imports/templates/{type}` | Geçmiş, ayrıntı, hata raporu, şablon. |

**Küçük görsel:** yüklemede en fazla 320 px WebP üretilir, `ProductDto.ThumbnailUrl` ile gider. Dosyası yoksa (eski görseller) alan null
olur ve istemci büyük görseli kullanır. Küçük görsel üretilemezse yükleme yine başarılıdır; eskisi silinir, uyarı loglanır.

**Migration (1 adet):** `CategoryRootNameUnique`, üst kategoriler için `Name` üzerinde `ParentId IS NULL` filtreli benzersiz indeks.
Mevcut indeks yalnızca alt kategorileri kapsıyor. Uygulamadan önce tekrar eden ad olup olmadığına bakılır.

**Yeni paketler** (web aramasında sürümler görüldü, lisanslar doğrulanamadı; görev 1'de paket dosyalarından kontrol edilir):

| Paket | Neden | Görülen sürüm |
|---|---|---|
| ClosedXML | Excel okuma/yazma (CLAUDE.md §3.2) | 0.105.1 |
| SkiaSharp | Küçük görsel (D-031) | 4.153.1 |
| file_picker | Excel seçme, şablon ve raporu kaydetme | 13.4.1 |

ClosedXML, SixLabors.Fonts'u dolaylı getirir. ImageSharp ile aynı üreticiden olduğu için çözülen sürümün lisansı ayrıca kontrol edilir ve
sürüm `Directory.Packages.props` içinde sabitlenir.

## Görevler

| # | Görev | Katman | Dosyalar | Kim yapar | Bağımlı | Doğrulama |
|---|---|---|---|---|---|---|
| ✅ 1 | Paket kontrolü: lisans (dolaylılar dahil), güvenlik açığı, derleme. `file_picker` kaydetme Android ve web'de destekleniyor mu? Uygun değilse dur, kullanıcıya sor. | Altyapı | `Directory.Packages.props`, `*.csproj`, `pubspec.yaml` | Ana | — | `dotnet list package --vulnerable --include-transitive`, iki taraf derlenir |
| ✅ 2 | Kategori indeksi ve migration | Infrastructure | `CategoryConfiguration.cs`, `Migrations/` | Ana | — | `ModelConfigurationTests`, `DatabaseTests` |
| ✅ 3 | Ürün kuralları: güncelleme ve silme servisi, denetim kaydı, eklemede EAN-13 kuralı. API ile Excel aynı servisi kullanır. | Application | `Products/ProductRegistrationService.cs`, `ProductInput.cs`, yeni `ProductAdminService.cs` | Ana | — | Birim testler; eski sürümle güncelleme 409 |
| ✅ 4 | Ürün yönetim uçları: DTO, sayfalı liste (arama, marka, kategori, aktiflik), controller, testler | Application + Api | `Products/ProductAdminModels.cs`, yeni `AdminProductsController.cs`, `ProductAdminTests.cs` | backend-yazici | 3 | 200/201/400/401/403/404/409 |
| ✅ 5 | Marka ve kategori yazma uçları; silme ve döngü kuralı | Application + Api | yeni `Catalog/BrandService.cs`, `CategoryService.cs`, iki controller, testler | backend-yazici | 2 | Aynı durum kodları + kullanımda 409, döngü 400 |
| ✅ 6 | Excel okuma/yazma: `IExcelReader`/`IExcelWriter`, güvenlik sınırları, şablon ve rapor üretimi | Application arayüz, Infrastructure | yeni `Common/Interfaces/IExcel*.cs`, `Infrastructure/Excel/` | Ana | 1 | Birim: bozuk zip, açılmış boyut sınırı, formül, yüzde, sayı barkod |
| ✅ 7 | Aktarım kuralları: hücre çözümleme, satır işleme, iş durumu | Application | yeni `DataImport/` | Ana | 3, 6 | Birim: fiyat biçimleri, ad eşleme, tekrar eden barkod |
| ✅ 8 | Aktarım uçları ve entegrasyon testleri | Api | yeni `ImportsController.cs`, `DataImport/ImportModels.cs`, `ImportTests.cs` | backend-yazici | 7 | Karışık dosya: geçerliler yazılır, rapor doğru satırı gösterir |
| ✅ 9 | Küçük görsel üretimi ve `ThumbnailUrl`. Bir kez kalan `Same_format_replaces_content_and_changes_version` testinin nedeni de araştırılır. | Application + Api | `Api/Images/*`, `ProductImageService.cs`, `CatalogModels.cs` | Ana | 1 | Boyut ve yön testi; bozuk görselde yükleme başarılı |
| ✅ 10 | Ortak sayfalama `core/paging/`'e taşınır (`PagedState`, `PagedController`, `PagedSearchField`, sayfa modeli) | Flutter | `features/pricing/**` → `core/paging/` | Ana | — | Mevcut pricing testleri geçer |
| ✅ 11 | Ürün yönetimi: liste, form, silme, görsel yükleme | Flutter | yeni `features/catalog/presentation/admin/`, repository, `app_router.dart` | Ana + /yeni-ozellik | 4, 5, 10 | Telefon ve geniş ekran |
| ✅ 12 | Marka ve kategori ekranı | Flutter | aynı klasör | Ana + /yeni-ozellik | 11 | 409 mesajı ekranda |
| ✅ 13 | Excel aktarımı: tür ve liste seçimi, şablon indirme, yükleme, sonuç, geçmiş, rapor indirme | Flutter | yeni `features/imports/` | Ana + /yeni-ozellik | 8, 10 | Çift dokunuşta tek istek; uzun aktarımda zaman aşımı yok |
| ✅ 14 | Kullanıcı yönetimi: liste (rol/aktiflik), ekle, düzenle, şifre sıfırla | Flutter | yeni `features/users/` | Ana + /yeni-ozellik | 10 | Bayi seçilince müşteri zorunlu |
| ✅ 15 | Katalog kartlarında küçük görsel | Flutter | `product.dart`, `product_dto.dart`, `product_card.dart` | Ana | 9 | `product_dto_test`, null ise büyük görsel |
| ✅ 16 | Yeni ekranların widget testleri | Flutter test | `test/features/{catalog,imports,users}/` | test-yazici | 11–15 | `flutter test` |
| ✅ 17 | Analiz uyarıları (çıkarsa) | Flutter | — | analiz-duzeltici | 16 | `flutter analyze` temiz |
| ✅ 18 | Belgeler: D-046 ürün yönetimi, D-047 Excel kuralları, D-048 küçük görsel; PROGRESS, README, CLAUDE.md §10 | Docs | `docs/*`, `README.md`, `CLAUDE.md` | Ana | hepsi | — |

Görevler tek tek, bu sırayla yürür. Her görevden sonra fark kontrol edilir ve commit mesajı önerilir; commit onayla atılır.

### Yeniden kullanılacaklar
- `RegistrationSupport` (doğrulama, 409'a çevirme, denetim JSON'u), `ProductRegistrationService.AddAsync` (ekle/geri getir),
  `PriceRules.MustBeValidPrice`, `PriceListService` içindeki kalem yazma ve denetim biçimi, `IProductSearch.Search`, `Paging`, `Ean13`.
- `ImageUploadFormAttribute` deseni (boyut aşımında Türkçe 400), `ProductImageStore` (geçici dosya ve taşıma).
- Flutter: `PricingActions` yenileme deseni, `customer_form_screen.dart` form ve 409 deseni, `money_input.dart`, `ean13.dart`, `AdminSection`.
- Ürün, marka, kategori veya Excel değişince katalog, ürün ayrıntısı ve filtreler yenilenir.
- Her yeni repository'nin Fake ve Api sürümü olur. Fake Excel'i çözümlemez, örnek sonuç döner; bu ekranda belirtilir.

## Bitti tanımının kanıtı

| Madde | Kanıt |
|---|---|
| Hatalı satırlı Excel'de rapor üretiliyor | Görev 8: 10 satırlık dosyada 4 farklı hata; JSON ve inen Excel'de satır no ile mesaj doğru |
| Geçerli satırlar aktarılıyor | Aynı test: kalan 6 satır veritabanında; ekleme, güncelleme ve geri getirme ayrı doğrulanır |
| Düzeltilen dosya tekrar yüklenebiliyor | Görev 8: inen rapor düzeltilip yüklenir, hepsi başarılı |

## Güvenlik (Bölüm 8)
- Yeni uçların tümü `AdminOnly`; bayi, temsilci ve personel için 403 testi.
- Excel: 5 MB, uzantı + içerik türü + zip imzası. Açılmış içerik en fazla 50 MB; boyut başlıktan değil okurken sayılır (zip bombası).
- Görsel: çözülmeden önce piksel sınırı (40 MP).
- Dosya adı yalnızca geçmişte göstermek için temizlenip saklanır, yol olarak kullanılmaz, loglanmaz. Yüklenen Excel diske yazılmaz.
- Rapor hücreleri metin yazılır; `=` ile başlayan değer formüle dönüşmez.
- DTO'lar yalnızca izinli alanları alır. Şifre hiçbir yanıt, log veya denetim kaydında yer almaz.
- Sayfalama en fazla 100; bağımlılık açığı taraması temiz.

## Doğrulama (kapanış)
1. API kapalıyken `cd backend; dotnet build; dotnet test` (açıkken 5000 portu dolu olduğundan bir test kalıyor).
2. `/kontrol` (`flutter analyze`, `flutter test`).
3. 5.000 satırlık dosyayla süre ölçülür. İstemci zaman aşımına yaklaşıyorsa satır sınırı düşürülür ve bildirilir.
4. Elle, Chrome + API, Admin: marka ekle → ürün ekle → şablonu indir → 3 doğru, 2 hatalı satır yükle → raporu indir, düzelt, yeniden yükle →
   ürün katalogda görünüyor mu? Fiyat Excel'ini bir listeye yükle. Personel ile bu ekranlar açılmamalı.
5. Elle, Android: Excel seçme ve rapor kaydetme.
6. `docs/token-olcum.md` için kullanıcıdan `/cost` çıktısı istenir.

## Kapsam dışı
Stok, arka plan iş kuyruğu, müşteri Excel'i, müşteriye özel fiyat Excel'i, `.xls`/`.csv`, eski görseller için toplu küçük görsel üretimi.
