# Katalog ve Sipariş Uygulaması

[![CI](https://github.com/Suaybhizar/katalog_siparis/actions/workflows/ci.yml/badge.svg)](https://github.com/Suaybhizar/katalog_siparis/actions/workflows/ci.yml)

Kozmetik toptan firması için katalog ve sipariş uygulaması. Flutter ile Android (telefon, tablet) ve web'de çalışır.

## Durum

- [x] Katalog ekranı: arama (ad, marka, barkod), kategori filtresi, sıralama (fiyat, Türkçe alfabe), ekran genişliğine göre 2–5 sütunlu ızgara
- [x] Arayüz tasarımı: "Porselen ve erik" tasarım sistemi, gömülü fontlar, telefonda kategori çipleri, geniş ekranda kategori kenar çubuğu
- [x] Ürün detay ekranı (barkodla tek ürün çeker): fiyat kartı (KDV hariç, KDV dahil, koli fiyatı), kopyalanabilir barkod
- [x] Katmanlı yapı: repository arayüzü domain'de, JSON dönüşümü data'da (DTO)
- [x] API bağlantısı: `--dart-define=USE_FAKE_API=false` ile gerçek API, varsayılan örnek veri
- [x] Türkçe yerelleştirme: `₺1.234,56` fiyat biçimi, Türkçe harflere duyarsız arama
- [x] Para tutarları kuruş cinsinden `int`
- [x] Sipariş akışı: müşteri seçimi, müşteriye özel fiyat (özel → fiyat listesi → genel), koli bazında sepet, KDV'li toplamlar, sipariş gönderme, sipariş listesi ve detayı
- [x] Gezinme: Katalog / Sepet / Siparişler sekmeleri; telefonda alt menü, tablet ve web'de yan menü
- [ ] Barkod okutma, çevrimdışı katalog
- [ ] Yönetim ekranları
- [x] Git, birim ve widget testleri, GitHub Actions (analyze + test)

## İlk kurulum

```
git clone https://github.com/Suaybhizar/katalog_siparis.git
cd katalog_siparis
flutter pub get
flutter run -d chrome
```

Android ve web platform dosyaları depoda hazır. Android cihazda çalıştırmak için telefonda USB hata ayıklamayı aç ve `flutter run` yaz.

## Çalıştırma

```
flutter run -d chrome                                   # örnek veri
flutter run -d chrome --dart-define=USE_FAKE_API=false  # API: http://localhost:5000/api/v1
flutter run --dart-define=USE_FAKE_API=false --dart-define=API_BASE_URL=https://api.sirketadi.com/api/v1
```

## Testler ve CI

```
flutter analyze
flutter test
```

`main` dalına her push ve pull request'te GitHub Actions aynı iki adımı çalıştırır (`.github/workflows/ci.yml`). Flutter sürümü CI'da 3.50.3'e sabitlenmiştir; yerelde de aynı sürüm kullanılır. Analizde hata, uyarı veya bilgi notu çıkarsa CI durur.

```
test/
  widget_test.dart                          Katalog ekranı, Türkçe arama, ürün detayı
  core/price_format_test.dart               ₺ biçimi (tr_TR)
  core/turkish_text_test.dart               Türkçe küçük harf, arama normalleştirme
  features/catalog/catalog_providers_test.dart   Kategori + arama filtresi, barkodla ürün
  features/catalog/product_test.dart             KDV dahil fiyat, kuruş yuvarlama
  features/catalog/product_dto_test.dart         API JSON → domain modeli
  features/catalog/catalog_layout_test.dart      Telefon/geniş ekran yerleşimi, sıralama, Türkçe alfabe
  features/customers/customer_pricing_test.dart  Fiyat sırası: özel → liste → genel
  features/orders/order_line_test.dart           Koli × adet, satır KDV'si, yuvarlama
  features/orders/cart_controller_test.dart      Sepet işlemleri, müşteri değişince fiyat, sipariş gönderme
  features/orders/order_flow_test.dart           Uçtan uca: müşteri seç → sepete ekle → gönder (telefon ve geniş ekran)
```

Birim testleri `productRepositoryProvider`'ı `overrideWithValue` ile küçük, sabit bir listeye bağlar; örnek veri değişse de testler bozulmaz.

## Klasör yapısı

```
lib/
  main.dart                  Uygulama girişi (ProviderScope)
  app.dart                   MaterialApp.router, tema
  core/
    config/env.dart          USE_FAKE_API, API_BASE_URL (--dart-define)
    network/api_client.dart  Dio
    formatting/              Türk lirası biçimi (tr_TR)
    text/turkish_text.dart   Türkçe küçük harf ve arama normalleştirme
    widgets/                 Ortak bileşenler (ProductImage, StatusView)
    router/app_router.dart   go_router rotaları; özellikleri yuvalar üzerinden birbirine bağlar
    router/app_shell.dart    Sekme kabuğu (NavigationBar / NavigationRail)
    theme/                   app_colors (renkler), app_tokens (boşluk, köşe, kırılım), app_theme (fontlar, ThemeData)
  features/
    catalog/
      domain/                Product modeli, ProductRepository arayüzü
      data/                  ProductDto, Fake ve Api repository
      application/           Riverpod sağlayıcıları (arama, filtre)
      presentation/          Ekranlar ve bileşenler
    customers/
      domain/                Customer, CustomerPricing (fiyat sırası), CustomerRepository
      data/                  Fake ve Api repository
      application/           Müşteri listesi, arama, seçili müşteri, müşteri fiyatları
      presentation/          Müşteri seçimi, başlıktaki müşteri düğmesi
    orders/
      domain/                Order, OrderLine (koli, KDV), OrderStatus, OrderRepository
      data/                  Fake ve Api repository
      application/           CartController (sepet), sepet satırları ve toplamlar, sipariş gönderme
      presentation/          Sepet, siparişler, sipariş detayı; sepete ekle, koli seçici, müşteri fiyatı
```

Yeni özellikler (`admin`, `auth`) aynı düzenle `features/` altına eklenir.

## Tasarım

**Yön: "Porselen ve erik".** Kozmetik ambalajlarının zarif, editoryal dili ile toptan ticaretin net, sayı odaklı arayüzü bir arada.

- **Renk:** sıcak porselen zemin (`#F6F1EB`), koyu erik metin ve butonlar (`#4B1F37`), kil gülü vurgu, şampanya ayrıntılar. Her kategorinin kendi yumuşak rengi ve ikonu var (`category_style.dart`); görseli olmayan ürünler bile birbirinden ayrışıyor. Yeni bir kategori adından türetilen sabit bir renk alır, kod değişikliği gerekmez.
- **Yazı:** başlıklar DM Serif Display, gövde ve fiyatlar IBM Plex Sans (fiyatlarda eşit genişlikli rakamlar), barkod IBM Plex Mono. Fontlar `assets/fonts` altında gömülü: internet olmadan da aynı görünür, testler ağ isteği yapmaz. Lisanslar (SIL OFL) uygulamanın Lisanslar sayfasına eklenir.
- **Yerleşim:** 600 px altı telefon, 1024 px üstü yatay tablet ve web (`Breakpoints`). Telefonda kategori çipleri, geniş ekranda sol kenar çubuğu ve sayıları. Izgara yüksekliği sistem yazı boyutuna göre hesaplanır, büyük yazıda taşma olmaz.
- **Bileşenler:** tasarım değerleri (renk, boşluk, köşe) tek yerde (`core/theme`), ekranlar sabit sayı yerine bunları kullanır. Material alt temaları (CardTheme vb.) Flutter sürümleri arasında değişebildiği için stiller doğrudan bileşenlerde.
- **Genişletme yuvaları:** `CatalogScreen(actions:, cardActionBuilder:, cardPriceBuilder:)`, `ProductCard(action:, price:)` ve `ProductDetailScreen(actionsBuilder:)`. Sipariş özelliği (müşteri düğmesi, müşteri fiyatı, sepete ekle) bu yuvalara `app_router.dart` içinde takılır; katalog sipariş kodunu import etmez.

## Mimari kararlar

- **Repository arayüzü domain'de:** Uygulama katmanı verinin örnek veriden mi API'den mi geldiğini bilmez. Testlerde sahte repository vermek tek satırdır.
- **DTO data katmanında:** API alan adları değişirse yalnızca `product_dto.dart` değişir, domain modeli ve ekranlar etkilenmez.
- **Kuruş cinsinden int:** `double` ile para tutmak yuvarlama hatası üretir (0,1 + 0,2 ≠ 0,3). Sepet ve sipariş toplamları kuruşla tam hesaplanır.
- **Fiyat sırası saf Dart'ta:** `CustomerPricing.resolve` müşteriye özel fiyat → müşterinin fiyat listesi → genel fiyat sırasını uygular. Flutter'a bağlı olmadığı için arayüz olmadan test edilir; API geldiğinde aynı kural sunucuda da uygulanmalı.
- **Sepet yalnızca barkod → koli sayısı tutar:** Fiyat sepette saklanmaz, seçili müşteriye göre `cartLinesProvider` içinde hesaplanır. Müşteri değişince sepet fiyatları kendiliğinden güncellenir.
- **Fiyat siparişe kopyalanır:** Gönderilen siparişin satırında birim fiyat ve müşteri adı saklanır; fiyat listesi sonradan değişse de eski siparişin tutarı değişmez.
- **Koli bazında giriş:** Toptan satış koli ile yapılır; adet = koli × koli içi. Koli bilgisi olmayan ürün 1 adetlik koli sayılır.
- **KDV satır bazında:** Her satırın KDV'si ayrı hesaplanıp yarım kuruş yukarı yuvarlanır, sonra toplanır; faturadaki satırlarla aynı sonucu verir.
- **Riverpod `Notifier` sepette:** Ekle, azalt, sil, adet gir işlemleri tek sınıfta toplanır ve `ProviderContainer` ile arayüzsüz test edilir.
- **`StatefulShellRoute`:** Her sekme kendi gezinme geçmişini korur; web'de her ekranın adresi vardır (`/cart`, `/orders/S-00001`).
- **Türkçe arama:** Dart'ın `toLowerCase()` metodu `I` harfini `ı` yerine `i` yapar. Arama metni ve ürün adı Türkçe kurala göre küçültülüp ASCII'ye indirilir, böylece "sampuan" "Şampuan"ı bulur.

## Teknoloji

Flutter, Riverpod (durum yönetimi), go_router (yönlendirme), Dio (HTTP), cached_network_image (ürün görselleri), gömülü fontlar (DM Serif Display, IBM Plex), intl + material_ui (Türkçe biçimler ve yerelleştirme).
