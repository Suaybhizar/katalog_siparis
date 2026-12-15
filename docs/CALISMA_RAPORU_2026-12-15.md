# Çalışma Raporu — 15 Aralık 2026

**Proje:** Kozmetik toptan firması için Flutter katalog ve sipariş uygulaması (`katalog_siparis`)
**Klasör:** `C:\Users\Suayb\OneDrive\Masaüstü\katalog_siparis`
**Flutter:** 3.50.3 stable · **Mimari:** özellik bazlı `domain / data / application / presentation`, Riverpod, go_router, Dio
**Arayüz dili:** Türkçe · **Hedef:** telefon, tablet, web

> Bu rapor, bugün yapılan bütün işleri, alınan kararları ve gerekçelerini, kodun şu anki durumunu ve yarın nereden devam edeceğimizi özetler. Rapordaki "şu anki durum" bilgileri, rapor yazılırken klasördeki dosyalar tek tek okunarak doğrulandı (yalnızca konuşmalardaki özetlere güvenilmedi).

---

## İçindekiler

1. [Özet](#1-özet)
2. [Başlangıç durumu](#2-başlangıç-durumu)
3. [Yapılan işler](#3-yapılan-işler)
   - 3.1 [Katmanların düzeltilmesi ve API bağlantısı](#31-katmanların-düzeltilmesi-ve-api-bağlantısı)
   - 3.2 [Arayüz tasarımı: "Porselen ve erik"](#32-arayüz-tasarımı-porselen-ve-erik)
   - 3.3 [Sipariş akışı (müşteriler + siparişler)](#33-sipariş-akışı-müşteriler--siparişler)
   - 3.4 [Testler, .gitignore ve GitHub Actions (CI)](#34-testler-gitignore-ve-github-actions-ci)
   - 3.5 [28 problemin çözümü: `material_ui` geçişi](#35-28-problemin-çözümü-material_ui-geçişi)
4. [Önemli mimari kararlar ve gerekçeleri](#4-önemli-mimari-kararlar-ve-gerekçeleri)
5. [Şu anki durum (doğrulandı)](#5-şu-anki-durum-doğrulandı)
6. [Açık kalan işler](#6-açık-kalan-işler)
7. [Yarın için önerilen sıra](#7-yarın-için-önerilen-sıra)
8. [Faydalı komutlar](#8-faydalı-komutlar)
9. [Yedekler ve proje dosyaları](#9-yedekler-ve-proje-dosyaları)

---

## 1. Özet

Gün başında uygulamada yalnızca örnek veriyle çalışan bir **katalog** ekranı vardı. Gün sonunda:

- **Katalog** katmanlı mimariye oturtuldu, API'ye bağlanmaya hazır hale geldi, Türkçe biçimlendirme ve Türkçe arama eklendi.
- Uygulamaya özgün bir **tasarım sistemi** ("Porselen ve erik") ve gömülü fontlar geldi.
- **Sipariş akışı** baştan yazıldı: müşteri seçimi, müşteriye özel fiyat, koli bazında sepet, KDV'li toplamlar, sipariş gönderme, sipariş listesi ve detayı.
- **Testler** (1 testten 45 test tanımına; ekranda 46 test sonucu) ve **GitHub Actions CI** eklendi.
- Flutter 3.50'deki `material.dart` kullanım dışı bildirimi nedeniyle IDE'de görünen **28 problem** gerçek bir paket geçişiyle (`material_ui`) çözüldü. `flutter analyze` artık "No issues found!" diyor.

Henüz yapılmayan en önemli adım: **`git init` ve GitHub'a push.** Klasörde `.git` yok.

---

## 2. Başlangıç durumu

Gün başındaki inceleme (hiçbir dosya değiştirilmeden) şunu gösterdi:

| Konu | Durum |
|---|---|
| Özellikler | Yalnızca `features/catalog`: liste (arama, kategori çipleri, 2–6 sütun ızgara) ve ürün detayı |
| Veri | `FakeProductRepository` içinde 8 örnek ürün |
| API | `dioProvider` ve `ApiProductRepository` yazılmış ama hiçbir yere bağlı değil |
| Sipariş, müşteri, yönetim | Hiç yok |
| Test | Tek bir widget testi |
| Git | Klasörde depo yok |

**Mimari sapmalar:**
- `ProductRepository` arayüzü `data/` klasöründeydi (olması gereken yer `domain/`).
- `fromJson` domain modelinin içindeydi (JSON dönüşümü data katmanına ait).
- `ProductImage` bileşeni `product_card.dart` içinde tanımlıydı ama detay ekranı da kullanıyordu.
- Detay ekranı tek ürünü bulmak için bütün listeyi çekip süzüyordu.

**Hatalar:**
- Fiyatlar `89.90 ₺` biçimindeydi (Türkçesi `89,90 ₺`); `intl` ve `flutter_localizations` yoktu.
- Arama Dart'ın `toLowerCase()` fonksiyonunu kullanıyordu; bu, Türkçe `I/ı` ve `İ/i` dönüşümünü yanlış yapar.
- Fiyatlar `double` tutuluyordu; sipariş toplamlarında kuruş hatası çıkardı.

Bu incelemeden sonra önerilen sıra: (1) sipariş akışı, (2) katman düzeltmesi + API + Türkçe biçim, (3) git + testler + CI. Bu işler gün içinde birbirine paralel yürütüldü.

---

## 3. Yapılan işler

### 3.1 Katmanların düzeltilmesi ve API bağlantısı

**Ne yapıldı**
- `ProductRepository` arayüzü `domain/product_repository.dart`'a taşındı; `getProducts()` ve yeni `getByBarcode()` metotları var.
- JSON dönüşümü modelden çıkarılıp `data/product_dto.dart` içine `ProductDto` olarak kondu (`ProductDto.fromJson(...).toDomain()`).
- `FakeProductRepository` ve `ApiProductRepository` ayrı dosyalara bölündü. API'de `GET /products/{barcode}` 404 dönerse `null` döner.
- Sahte/gerçek veri seçimi `lib/core/config/env.dart` içinde `--dart-define` ile yapılıyor:
  - `USE_FAKE_API` (varsayılan `true`, yani backend olmadan da `flutter run` çalışır)
  - `API_BASE_URL` (varsayılan `http://localhost:5000/api/v1`)
- Detay ekranı artık `productByBarcodeProvider` (`FutureProvider.autoDispose.family<Product?, String>`) ile tek ürünü çekiyor.
- `ProductImage` ortak bileşen olarak `lib/core/widgets/product_image.dart`'a taşındı.
- Türkçe yerelleştirme: uygulama `tr_TR` ile açılıyor, fiyatlar `lib/core/formatting/price_format.dart` üzerinden gösteriliyor:
  - `formatKurus(int)` → `"₺1.234,56"`
  - `formatKurusExVat(int)` → `"₺89,90 + KDV"`
- Türkçe arama: `lib/core/text/turkish_text.dart` içindeki `normalizeForSearch` Türkçe kurala göre küçültüp harfleri ASCII'ye indiriyor. "sampuan" yazınca "Şampuan" bulunuyor.
- **Para kuruş cinsinden `int`:** Sipariş işinin isteğiyle bu adıma katıldı. `Product.price` (double) kaldırıldı; yerine `priceKurus` (int) ve `priceWithVatKurus` (int, yuvarlanmış) geldi. DTO, API'den gelen ondalıklı TL'yi `(num * 100).round()` ile kuruşa çeviriyor.
- Liste ve detay ekranına hata durumunda **"Tekrar dene"** düğmesi eklendi (artık gerçek ağ isteği yapılabiliyor).
- README'ye "Mimari kararlar" bölümü eklendi.

**Yeni dosyalar:** `lib/core/config/env.dart`, `lib/core/formatting/price_format.dart`, `lib/core/text/turkish_text.dart`, `lib/core/widgets/product_image.dart`, `catalog/domain/product_repository.dart`, `catalog/data/product_dto.dart`, `catalog/data/fake_product_repository.dart`, `catalog/data/api_product_repository.dart`, `test/core/price_format_test.dart`, `test/core/turkish_text_test.dart`, `test/features/catalog/product_dto_test.dart`

**Değişen dosyalar:** `pubspec.yaml`, `README.md`, `lib/app.dart`, `lib/core/network/api_client.dart`, `catalog/domain/product.dart`, `catalog/application/catalog_providers.dart`, `catalog/presentation/catalog_screen.dart`, `product_detail_screen.dart`, `widgets/product_card.dart`, `test/widget_test.dart`

**Kaldırılan dosya:** eski `lib/features/catalog/data/product_repository.dart`. Önce Remote Control ile `_silinenler_2026-12-15\` klasörüne taşındı; şu anda o klasör de klasörde yok (doğrulandı). Yedeği proje dosyalarında duruyor (bkz. Bölüm 9).

### 3.2 Arayüz tasarımı: "Porselen ve erik"

**Not:** "frontend design" adında bir skill istenmişti, ama hesapta böyle bir skill **yoktu**, yüklenemedi. Tasarım aynı ilkelerle elle yapıldı; projenin kendi skill'i (`katalog-siparis-flutter`) kullanıldı.

**Tasarım yönü:** Kozmetik ambalajlarının zarif, editoryal dili ile toptan ticaretin net, sayı odaklı arayüzü bir arada.
- **Renk:** sıcak porselen zemin (`#F6F1EB`), koyu erik metin ve butonlar (`#4B1F37`), kil gülü vurgu, şampanya ayrıntılar. Her kategorinin kendi yumuşak rengi ve ikonu var; görseli olmayan ürünler bile ayırt ediliyor. Yeni bir kategori, adından türetilen sabit bir renk alıyor.
- **Yazı:** başlıklar DM Serif Display, gövde ve fiyatlar IBM Plex Sans (eşit genişlikli rakamlar), barkod IBM Plex Mono.
- **Yerleşim:** 600 px altı telefon, 1024 px üstü yatay tablet ve web (`Breakpoints`). Telefonda kategori çipleri (`CategoryPills`), geniş ekranda sayılarıyla sol kenar çubuğu (`CategorySidebar`).
- **Katalog:** serif başlık, hap şeklinde arama, sıralama menüsü (Önerilen, fiyat artan/azalan, Türkçe alfabeye göre ad), kartlarda "Koli içi 24" rozeti, web'de üstüne gelince hafif yükselme.
- **Ürün detayı:** konum satırı (Katalog / Cilt Bakımı), fiyat kartı (birim, KDV dahil, koli fiyatı), kopyalanabilir barkod.
- Boş liste, hata ve "bulunamadı" durumları tek bir ortak görünümde (`StatusView`).
- **Genişletme yuvaları:** Sipariş özelliği katalog koduna dokunmadan eklenebilsin diye boş yerler bırakıldı: `CatalogScreen(actions:)`, `ProductCard(action:)`, `ProductDetailScreen(actionsBuilder:)`.

**Yeni dosyalar:** `assets/fonts/` (6 TTF + 2 OFL lisansı), `lib/core/theme/app_colors.dart`, `lib/core/theme/app_tokens.dart` (AppSpace, AppRadius, Breakpoints), `lib/core/widgets/status_view.dart`, `catalog/application/catalog_view_providers.dart` (sıralama, `compareTurkish`), `catalog/presentation/widgets/product_artwork.dart`, `category_style.dart`, `category_filter.dart`, `catalog_search_field.dart`, `test/features/catalog/catalog_layout_test.dart`

**Değişen dosyalar:** `pubspec.yaml` (fontlar), `lib/main.dart` (font lisansları Lisanslar sayfasına), `lib/core/theme/app_theme.dart`, `catalog_screen.dart`, `product_detail_screen.dart`, `product_card.dart`, `test/widget_test.dart`, `README.md` (Tasarım bölümü)

**Kararlar ve nedenleri:**
- **Fontlar gömülü** (paketle internetten çekilmiyor): internet olmadan aynı görünür, testler ağ isteği yapmaz. IBM Plex Sans, Google Fonts'ta artık yalnızca "variable" olarak bulunduğu için npm'deki woff dosyalarından TTF'e çevrildi.
- **Tasarım değerleri tek yerde** (`core/theme`): ekranlarda sabit sayı yok, tema değişikliği tek dosyadan yapılır.
- **Izgara yüksekliği sistem yazı boyutuna göre hesaplanıyor:** büyük yazı ayarında kartlar taşmıyor (erişilebilirlik).
- **Material alt temaları yerine stiller bileşenlerde:** CardTheme gibi alt temalar Flutter sürümleri arasında değişebiliyor.

Ekran görüntüleri: `/mnt/project-files/tasarim/`

### 3.3 Sipariş akışı (müşteriler + siparişler)

Plan: `/mnt/project-files/siparis-akisi/plan.md` · Özet: `/mnt/project-files/siparis-akisi/ozet.md`

**Ne yapıldı**
- **Müşteriler (`features/customers`):** müşteri listesi ve arama, müşteri seçimi, başlıkta "Müşteri seç" düğmesi, müşteriye özel fiyat bilgisi.
- **Siparişler (`features/orders`):** koli bazında sepet, KDV hariç / KDV / genel toplam, sipariş notu, sipariş gönderme, sipariş listesi ve sipariş detayı (durum çipiyle).
- **Katalog bağlantısı:** kartlarda seçili müşterinin fiyatı (özel ya da liste fiyatıysa vurgulu renkle), sepet simgesine her dokunuşta 1 koli; detay ekranında müşteri fiyatı, koli fiyatı ve koli adedi seçici (`ProductOrderPanel`).
- **Gezinme:** `StatefulShellRoute` ile Katalog / Sepet / Siparişler sekmeleri. Telefonda alt menü (`NavigationBar`), 600 px üstünde yan menü (`NavigationRail`). Kabuk: `lib/core/router/app_shell.dart`.
- **Rotalar:** `/`, `/product/:barcode`, `/cart`, `/orders`, `/orders/:id`, `/customers`.
- Örnek müşteriler: "Güzellik Dünyası Kozmetik" (Bayi fiyat listesi) ve "Işıl Parfümeri" (özel fiyatlar).
- Tasarımın yuvalarına küçük eklemeler: `ProductCard(price:)`, `CatalogScreen(cardActionBuilder:, cardPriceBuilder:)`.

**Yeni dosyalar**
- `lib/core/router/app_shell.dart`
- `customers/domain/`: `customer.dart`, `customer_pricing.dart`, `customer_repository.dart`
- `customers/data/`: `fake_customer_repository.dart`, `api_customer_repository.dart`
- `customers/application/customer_providers.dart`
- `customers/presentation/`: `customer_select_screen.dart`, `widgets/selected_customer_button.dart`
- `orders/domain/`: `order.dart`, `order_line.dart`, `order_status.dart`, `order_repository.dart`
- `orders/data/`: `fake_order_repository.dart`, `api_order_repository.dart`
- `orders/application/`: `cart_controller.dart`, `order_providers.dart`
- `orders/presentation/`: `cart_screen.dart`, `orders_screen.dart`, `order_detail_screen.dart`, `date_text.dart`
- `orders/presentation/widgets/`: `add_to_cart_button.dart`, `case_quantity_stepper.dart`, `customer_price_text.dart`, `product_order_panel.dart`, `order_status_chip.dart`
- Testler: `test/features/customers/customer_pricing_test.dart`, `test/features/orders/order_line_test.dart`, `cart_controller_test.dart`, `order_flow_test.dart`

**Değişen dosyalar:** `lib/core/router/app_router.dart`, `catalog_screen.dart`, `product_card.dart`, `test/widget_test.dart` (başlık kontrolü artık `TOPTAN KATALOG` ile, çünkü "Katalog" yan menüde de geçiyor), `README.md`

**Ara sürümden kalan iki dosya** (`cart_button.dart`, `product_price_label.dart`) silinmesi istenmişti; şu anda klasörde **yoklar** (doğrulandı).

### 3.4 Testler, .gitignore ve GitHub Actions (CI)

**Ne yapıldı**
- `test/features/catalog/catalog_providers_test.dart`: kategori ve arama filtresi, `sampuan` / `ŞAMPUAN` / `IŞILTI` gibi Türkçe yazımlar, barkodla ürün getirme.
- `test/features/catalog/product_test.dart`: KDV dahil fiyatın kuruşa yuvarlanması.
- Testler önce eski koda göre yazılmıştı; katman düzeltmesinden sonra yeni koda (`priceKurus`, `ProductDto`, domain'deki `ProductRepository`, `matchesSearch`) göre yeniden yazıldı.
- `.gitignore`: `.env`, `.env.*` ve `*.log` eklendi (gizli anahtarlar ve günlükler depoya girmesin diye).
- `.github/workflows/ci.yml`: her `main` push'unda ve pull request'te `flutter pub get` → `flutter analyze --no-fatal-infos` → `flutter test`. Flutter 3.50.3'e sabitlendi, önbellek açık, aynı dalda yeni push gelince eski çalışma iptal ediliyor. Uzaktan klasör araçları `.github`'a yazamadığı için bu dosya Remote Control oturumuyla yazıldı.
- README'ye "Testler ve CI" bölümü eklendi.

**Kararlar ve nedenleri:**
- **Testlerde `overrideWithValue`:** Birim testleri `productRepositoryProvider`'ı küçük, sabit bir listeye bağlıyor; örnek veri değişse de testler bozulmuyor.
- **Flutter sürümü CI'da sabit:** "Benim makinemde çalışıyor" sorununu önler.
- **CV açısından:** Yeşil CI rozeti ve anlamlı testler, projeye bakan birine kodun bakımlı olduğunu ilk bakışta gösterir.

### 3.5 28 problemin çözümü: `material_ui` geçişi

**Sorun:** IDE'nin Problems panelinde 28 problem görünüyordu. Hepsi aynı nedendendi: Flutter 3.50 ile `package:flutter/material.dart` kullanım dışı (deprecated) oldu, Material bileşenleri artık ayrı `material_ui` paketinde.

**Ne yapıldı (Flutter'ın resmi geçiş rehberine göre):**
1. `material_ui: ^1.14.0` paketi eklendi.
2. `dart fix --apply --code=migrate_design_widgets` ile 27 dosyadaki import `package:material_ui/material_ui.dart` oldu.
3. `app.dart`'ta `flutter_localizations` importu yeni paketle çakışıyordu, kaldırıldı. `GlobalMaterialLocalizations.delegates` artık `material_ui`'dan geliyor; Türkçe metinler aynen çalışıyor.
4. `flutter_localizations` bağımlılığı `pubspec.yaml`'dan çıkarıldı.

**Neden uyarı susturulmadı?** `// ignore` eklemek kolaydı ama eski import ileride tamamen kaldırılacak. Gerçek geçiş kodu güncel tutuyor.

**Değişen dosyalar:** `pubspec.yaml`, `pubspec.lock`, `lib/` altında 24 Dart dosyası (`app.dart`, `main.dart` dahil), `test/` altında 3 dosya (yalnızca import satırı).

Kaynak: https://docs.flutter.dev/release/breaking-changes/material-ui-and-cupertino-ui

---

## 4. Önemli mimari kararlar ve gerekçeleri

CV'de ve mülakatta anlatılabilecek kararlar:

| Karar | Neden |
|---|---|
| Repository arayüzü `domain`'de | Uygulama katmanı verinin nereden geldiğini bilmez; testte sahte repository vermek tek satır. |
| DTO `data` katmanında | API alan adları değişirse yalnızca `*_dto.dart` değişir; model ve ekranlar etkilenmez. |
| Para kuruş cinsinden `int` | `double` ile 0,1 + 0,2 ≠ 0,3; faturada 1 kuruş fark kabul edilmez. |
| KDV satır bazında, yarım kuruş yukarı (`vatOfKurus`) | Faturadaki satırlarla kuruşu kuruşuna aynı toplam. |
| Fiyat sırası saf Dart'ta (`CustomerPricing.resolve`): özel → liste → genel | Flutter'dan bağımsız, arayüzsüz test edilir. Backend gelince aynı kural sunucuda da uygulanmalı. |
| Sepet yalnızca barkod → koli sayısı tutar | Fiyat `cartLinesProvider`'da seçili müşteriye göre hesaplanır; müşteri değişince fiyatlar kendiliğinden güncellenir. |
| Fiyat siparişe kopyalanır | Fiyat listesi sonradan değişse de eski siparişin tutarı değişmez. |
| Koli bazında giriş | Toptan satış koliyle yapılır; adet = koli × koli içi. Koli bilgisi olmayan ürün 1 adetlik koli. |
| Sepette Riverpod `Notifier` | Ekle/azalt/sil işlemleri tek sınıfta, `ProviderContainer` ile arayüzsüz test edilir. |
| Katalog sipariş kodunu import etmez (yuvalar) | Özellikler arası döngüsel bağımlılık yok; bağlantı `app_router.dart`'ta kurulur. |
| `StatefulShellRoute` | Her sekme kendi geçmişini korur; web'de her ekranın adresi var (`/orders/S-00001`). |
| `--dart-define` ile sahte/gerçek API | Backend olmadan geliştirme ve demo; CI'da ek ayar gerekmez. |
| Türkçe arama normalizasyonu | `toLowerCase()` `I`'yı `i` yapar; sahada hızlı yazarken "sampuan" da "Şampuan"ı bulur. |
| Gömülü fontlar | Çevrimdışı tutarlı görünüm, testlerde ağ isteği yok. |
| `material_ui`'ya gerçek geçiş | Uyarıyı susturmak yerine kodu Flutter'ın yeni yapısına taşımak. |

---

## 5. Şu anki durum (doğrulandı)

Rapor yazılırken klasör listelendi ve kilit dosyalar okundu.

**Klasör yapısı (özet)**
```
lib/
  app.dart, main.dart
  core/  config, formatting, network, router (app_router, app_shell), text, theme, widgets
  features/
    catalog/    domain, data, application, presentation (+ widgets)
    customers/  domain, data, application, presentation (+ widgets)
    orders/     domain, data, application, presentation (+ widgets)
test/        11 test dosyası
assets/fonts/ 6 font + 2 lisans
.github/workflows/ci.yml
```

| Kontrol | Sonuç |
|---|---|
| `material.dart` importu kalan dosya | **Yok** (lib ve test tarandı) |
| `pubspec.yaml` bağımlılıkları | flutter_riverpod ^2.6.1, go_router ^14.6.2, dio ^5.7.0, cached_network_image ^3.4.1, intl: any, material_ui ^1.14.0 (flutter_localizations kaldırılmış) |
| Eski `catalog/data/product_repository.dart` | Yok |
| `cart_button.dart`, `product_price_label.dart` | Yok |
| `_silinenler_2026-12-15` klasörü | Yok |
| `.github/workflows/ci.yml` | Var (897 bayt) |
| `.git` klasörü | **Yok** — depo henüz başlatılmamış |
| Test dosyaları | 11 dosya, 45 `test`/`testWidgets` tanımı (son çalıştırmada 46 test geçti olarak raporlandı) |
| `flutter analyze` | Son çalıştırmada (material_ui geçişinden sonra, kullanıcının bilgisayarında) "No issues found!" |
| Platformlar | `android/` ve `web/` var; iOS klasörü yok |

**Gün içindeki test sayısı:** 1 → 14 → 27 → 28 → 30 → 46.

---

## 6. Açık kalan işler

### Hemen yapılması gerekenler
1. **Git ve GitHub (yapılmadı).** Klasörde `.git` yok. Komutlar Bölüm 8'de. GitHub'da önce boş bir `katalog_siparis` deposu açılmalı.
2. **README'de güncel olmayan birkaç satır var** (bugün düzeltilmedi, bu rapor kod değiştirmiyor):
   - "Durum" listesinde **Git** `[x]` işaretli, ama depo henüz yok.
   - "Testler ve CI" bölümü `--no-fatal-infos`'u "material.dart bildirimleri" ile açıklıyor; geçişten sonra bu bildirimler kalmadı. CI'da `--no-fatal-infos` istenirse düz `flutter analyze` yapılabilir.
   - "Teknoloji" satırında hâlâ `flutter_localizations` yazıyor; artık `material_ui` var.
   - "İlk kurulum" bölümü `flutter create .` öneriyor; `android/` ve `web/` zaten var.
3. **Yerel `.gitignore`**: `_silinenler_*/` satırı yok. Klasör şu an olmadığı için sorun değil; tekrar oluşturulursa eklenmeli.
4. **Temp'teki yedek:** `material_ui` geçişinden önceki dosyaların yedeği `C:\Users\Suayb\AppData\Local\Temp\claude\...\scratchpad\yedek` klasöründe. Git kurulduktan sonra gerek kalmaz, silinebilir.

### Bilinen eksikler ve fikirler
- **Gerçek backend:** README'ye göre hedef ASP.NET Core API (`/api/v1`). Uygulama tarafı hazır (`USE_FAKE_API=false`); API henüz yok. Fiyat sırası kuralı sunucuda da uygulanmalı.
- **Yönetim (admin) paneli:** ürün, fiyat listesi, müşteri ve sipariş durumu yönetimi. `features/admin` olarak aynı düzenle eklenebilir.
- **Kimlik doğrulama (`features/auth`):** satış temsilcisi girişi, token ile Dio interceptor.
- **Barkod okutma** (kamera ile ürün bulma).
- **Çevrimdışı katalog** (sahada internet olmadan çalışma).
- **CV için:** GitHub'a push sonrası README'ye CI rozeti ve `/mnt/project-files/tasarim/` altındaki ekran görüntülerini eklemek.
- **"frontend design" skill'i:** hesapta bulunmadığı için kullanılamadı. İstenirse ileride eklenip tasarım gözden geçirilebilir.

---

## 7. Yarın için önerilen sıra

1. `flutter pub get`, `flutter analyze`, `flutter test` ile her şeyin hâlâ yeşil olduğunu gör.
2. `git init` → ilk commit → GitHub'a push → Actions'ta CI'ın yeşil yandığını kontrol et.
3. README'deki güncel olmayan satırları düzelt, CI rozeti ve ekran görüntülerini ekle.
4. Sonraki büyük iş için birini seç: **gerçek backend (ASP.NET Core)** ya da **yönetim paneli**. Backend önce gelirse admin paneli gerçek veriyle yazılır.

---

## 8. Faydalı komutlar

```powershell
cd $env:USERPROFILE\OneDrive\Masaüstü\katalog_siparis

flutter pub get
flutter analyze
flutter test
flutter run -d chrome                                    # örnek veri
flutter run -d chrome --dart-define=USE_FAKE_API=false   # gerçek API: http://localhost:5000/api/v1
```

**Git ve GitHub (henüz yapılmadı):**
```powershell
git init -b main
git add .
git commit -m "Ilk surum: katalog, siparis akisi, testler ve CI"
git remote add origin https://github.com/Suaybhizar/katalog_siparis.git
git push -u origin main
```
`git remote` adımından önce GitHub'da `katalog_siparis` adında **boş** bir depo aç (README eklemeden). Push'tan sonra **Actions** sekmesinde CI çalışır.

**Uygulamayı denemek için:** başlıktaki "Müşteri seç" → "Işıl Parfümeri" (özel fiyatlar) veya "Güzellik Dünyası Kozmetik" (Bayi listesi) → kartlardaki sepet simgesi → Sepet sekmesi → "… için siparişi gönder" → Siparişler sekmesi.

---

## 9. Yedekler ve proje dosyaları

| Konum | İçerik |
|---|---|
| `/mnt/project-files/yedek/katalog-katmanlar-2026-12-15/` | Katman düzeltmesinden önceki eski katalog dosyaları |
| `/mnt/project-files/git-test-ci/` | Test, `.gitignore`, README ve `ci.yml` taslakları |
| `/mnt/project-files/siparis-akisi/plan.md`, `ozet.md` | Sipariş akışı planı ve değişen dosya özeti |
| `/mnt/project-files/tasarim/` | Tasarım ekran görüntüleri |
| `C:\Users\Suayb\AppData\Local\Temp\claude\...\scratchpad\yedek` | `material_ui` geçişinden önceki dosyalar |

> Not: `/mnt/project-files/katalog_siparis/` altındaki kopya **eski** (`material_ui` geçişinden önceki hali, hâlâ `material.dart` kullanıyor). Asıl ve güncel kod bilgisayarındaki klasördedir.
