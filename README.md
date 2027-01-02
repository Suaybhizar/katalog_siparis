# Katalog ve Sipariş Uygulaması

[![CI](https://github.com/Suaybhizar/katalog_siparis/actions/workflows/ci.yml/badge.svg)](https://github.com/Suaybhizar/katalog_siparis/actions/workflows/ci.yml)

Kozmetik toptan firması için katalog ve sipariş sistemi. Flutter istemcisi Android (telefon, tablet) ve web'de çalışır; sunucu ASP.NET Core 10 Web API + SQL Server. Yönetim ekranları aynı uygulamanın içinde, yönetici rolüyle açılır.

## Durum

Ayrıntılı ilerleme: [docs/PROGRESS.md](docs/PROGRESS.md)

- [x] **Faz 0 — Hazırlık:** durum raporu, `PROGRESS` ve `DECISIONS` belgeleri, `.gitignore`
- [x] **Faz 1 — Backend iskeleti:** katmanlar, EF Core, migration, seed, `/health`, Swagger, ProblemDetails, CI
  - [x] Faz 2 öncesi düzeltmeler: seed yalnızca Development'ta, eksik seed kullanıcıları, silinen ürün/müşterinin aynı anahtarla geri getirilmesi (çakışmada 409)
- [x] **Faz 2 — Kimlik doğrulama:** JWT (15 dk) + rotasyonlu refresh token, hesap kilitleme, rate limiting, 4 rol ve politikalar, admin için kullanıcı API'si; Flutter giriş ekranı, güvenli token saklama, otomatik yenileme, rol bazlı yönlendirme
  - [x] Faz 3 öncesi düzeltmeler: release derlemede sahte mod engellendi (demo şifresi pakete girmiyor, CI'da denetleniyor), refresh token tekrarında 30 sn tolerans (çoklu sekme), politika rol testleri, gerçek API ile uçtan uca giriş denemesi
- [x] **Faz 3 — Katalog (API):** sayfalama, Türkçe arama, marka/kategori filtresi, görseller, sunucuda rol bazlı fiyat
  - [x] API: sayfalı ürün listesi, Türkçe harf duyarsız arama, marka ve alt kategorili filtre, sunucuda müşteriye göre fiyat ve nesne bazlı yetki, görseller
  - [x] İstemci: sonsuz kaydırma, 300 ms gecikmeli sunucu araması, API'den kategori ve marka, sepet ürün özetini tutar
- [x] **Faz 4 — Müşteriler ve fiyatlandırma:** müşteri, fiyat listesi ve özel fiyat yönetimi; nesne bazlı müşteri erişimi; satır iskontosu
  - [x] Fiyat önceliği sunucuda (özel → müşteri listesi → varsayılan liste → temel fiyat); istemcide müşteri seçimi
  - [x] API: müşteri CRUD (rol bazlı görünürlük, KVKK denetimi), fiyat listeleri ve kalemleri, müşteriye özel fiyat, satır iskontosu alanları; fiyat önceliği uçtan uca testli
  - [x] İstemci: müşteri seçimi API'den (sayfalı, Türkçe sunucu araması)
  - [x] Yönetim sekmesi (yalnızca admin): müşteri ekle/düzenle/sil, fiyat listeleri (varsayılan, Istanbul gününe göre geçerlilik, ürün fiyatları), müşteriye özel fiyatlar
- [x] **Faz 5 — Sepet ve sipariş:** idempotency, durum akışı, sipariş geçmişi
  - [x] İstemci: adet bazında sepet, KDV'li toplamlar, sipariş gönderme, sipariş listesi ve detayı
  - [x] Durum akışı: sunucuda geçiş kuralları (geçersiz geçiş 409), rol/sahiplik yetkisi, durum geçmişi tablosu; detay ekranında sonraki adım düğmeleri ve geçmiş
  - [x] Sipariş oluşturma ve listeleme API'si, idempotency; listede durum filtresi
  - [x] `integration_test` akışı: giriş → katalog → sepet → sipariş → liste → detay
- [x] **Faz 5B — Sipariş düzeltmeleri:** bayi sepetle kendi adına sipariş verir, miktar adet bazında, bayi onaydan önce iptal edebilir
- [x] **Faz 6 — Yönetim:** ürün, marka, kategori ve kullanıcı yönetimi; Excel ile toplu ürün ve fiyat aktarımı (hata raporlu); görsel yükleme
  - [x] Görsel yükleme: API (yalnızca admin, JPG/PNG/WebP, en fazla 2 MB) ve ürün detayında "Görsel yükle" düğmesi
  - [x] Ürün yönetimi ekranı: liste (arama, marka, kategori, durum), ekleme, düzenleme, silme, görsel yükleme
  - [x] Marka ve kategori yönetimi ekranı (alt kategori, sıra; kullanılan kayıt silinemez)
  - [x] Excel ile toplu ürün ve fiyat aktarımı: şablon, sonuç, geçmiş, düzeltilip yeniden yüklenebilen hata raporu
  - [x] Kullanıcı yönetimi ekranı: ekleme, rol, bayinin müşterisi, pasife alma, şifre sıfırlama
  - [x] Katalog kartlarında küçük boyutlu görsel (en fazla 320 px WebP)
- [ ] **Faz 7 — Barkod okuma:** kamera (Android) ve elle giriş (web dahil) ile ürün bulma, adet seçip sepete ekleme. Kod ve testler hazır, emülatörde doğrulandı, gerçek telefonda deneme bekliyor
- [x] **Faz 8 — Çevrimdışı katalog (Android):** internet yokken katalog ve müşteri fiyatları cihazdan açılır; sipariş kuyruğa girer, bağlantı gelince bir kez gönderilir, fiyat değiştiyse onay istenir. Emülatörde doğrulandı, gerçek telefonda deneme bekliyor
- [x] **Faz 9 — Raporlar:** Yönetim sekmesinde Admin ve Personel için üç rapor, grafiklerle
  - [x] Sipariş özeti: Admin ve Personel için gün gün sipariş sayısı ve KDV dahil toplam (Istanbul günü, iptaller hariç) ve durumlara göre dağılım; günlük ve aylık grafik
  - [x] Müşteri satışları: müşteri başına sipariş sayısı ve tutar, büyükten küçüğe
  - [x] En çok satanlar: tutara veya adete göre ürün sıralaması
- [x] **Faz 10 — Sağlamlaştırma:** güvenlik denetimi, Android release, canlıya alma hazırlığı
  - [x] Güvenlik denetimi ve raporu; web oturumu HttpOnly çerezde, genel istek sınırı, üretim ayarı denetimi
  - [x] Excel indirme: ürünler, fiyat listeleri, siparişler, raporlar, müşteriler
  - [x] KVKK: silinen müşteriyi anonimleştirme
  - [x] İmzalı release APK (R8, ikon, açılış ekranı), yedekleme betikleri, performans ölçümü
- [x] **Faz 11 — Yönetici izniyle müdahale:** Personel ve Satış Temsilcisi sipariş durumunu yalnızca Admin'in verdiği izinle değiştirir; izni veren yönetici geçmişe yazılır, geri alınan izin hemen biter
- [x] **Faz 12 — Uygulama içi güncelleme ve güvenlik standartları:** yeni sürüm uygulamadan kurulur; kod OWASP ASVS 5.0, API Top 10 ve MASVS'ye göre dosya dosya incelendi
  - [x] CI'da imzalı APK yayını; istemcide SHA-256, sürüm ve imza denetimi
  - [x] Anında iptal edilen oturum, 30 gün sınırı, kendi şifresini değiştirme, yaygın şifre denetimi
  - [x] En az yetkili veritabanı hesabı, üretimde şifreli bağlantı zorunluluğu, CodeQL ve Dependabot

Hazır olan altyapı: "Porselen ve erik" tasarım sistemi, katmanlı yapı (domain / data / application / presentation), Türkçe para biçimi ve arama, kuruş cinsinden `int` para, birim ve widget testleri, GitHub Actions (analyze + test + release web derlemesinde demo bilgisi denetimi).

## Belgeler

- [docs/PROGRESS.md](docs/PROGRESS.md) — faz durumu, mevcut durum raporu, sıradaki adım
- [docs/DECISIONS.md](docs/DECISIONS.md) — teknik kararlar ve gerekçeleri
- [docs/SECURITY.md](docs/SECURITY.md) — güvenlik denetimi ve kalan riskler
- [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md) — barındırma karşılaştırması, sunucu kurulumu, yedekleme
- [docs/KURULUM.md](docs/KURULUM.md) — otomatik yayın, yeni sürüm çıkarma, telefona kurma
- [SECURITY.md](SECURITY.md) — güvenlik açığı bildirimi · [CONTRIBUTING.md](CONTRIBUTING.md) — katkı kuralları
- [CHANGELOG.md](CHANGELOG.md) — sürüm notları
- [CLAUDE.md](CLAUDE.md) — mimari, iş kuralları, güvenlik kontrol listesi, yol haritası

## Backend

`backend/` klasöründe ASP.NET Core 10 Web API, Onion / Clean Architecture, EF Core + SQL Server.

```
backend/
  src/
    KatalogSiparis.Domain/          Entity'ler, enum'lar, EAN-13; hiçbir pakete bağımlı değil
    KatalogSiparis.Application/     Arayüzler, doğrulama, giriş/yenileme (AuthService), kullanıcı yönetimi, ürün/müşteri kayıt servisleri
    KatalogSiparis.Infrastructure/  AppDbContext, yapılandırmalar, migration'lar, denetim, seed, JWT
    KatalogSiparis.Api/             Program.cs, controller'lar (auth, users), yetki politikaları, rate limiting, ProblemDetails, Swagger
  tests/
    KatalogSiparis.UnitTests/         EAN-13, seed verisi, denetim/soft delete (veritabanısız)
    KatalogSiparis.IntegrationTests/  WebApplicationFactory + ayrı test veritabanı (`KatalogSiparis_Test`)
```

**Gerekenler:** .NET SDK 11 (`net10.0` hedefini derler), SQL Server (geliştirme ve test veritabanları). Docker ve LocalDB gerekmez. Testler için başka sunucu: `KATALOG_TEST_CONNECTION` ortam değişkeni; veritabanı adında `_Test` olmalıdır, çünkü testler onu silip yeniden kurar.

Geliştirme veritabanı `appsettings.Development.json` içinde `Server=SUAYB` (Windows kimlik doğrulaması) olarak ayarlı. Başka bir bilgisayarda kendi sunucunu yazman gerekir; bunu repodaki dosyayı değiştirmeden yapabilirsin:

```
dotnet user-secrets set "ConnectionStrings:Default" "Server=<sunucu>;Database=KatalogSiparis;Trusted_Connection=True;Encrypt=True;TrustServerCertificate=True" --project src/KatalogSiparis.Api
```

```
cd backend
dotnet tool restore
dotnet build
dotnet test

# JWT imza anahtarı (en az 32 karakter, rastgele; yoksa API açılmaz)
dotnet user-secrets set "Jwt:Key" "<uzun-rastgele-deger>" --project src/KatalogSiparis.Api

# Seed kullanıcıları için şifreler (yalnızca geliştirme; repoya yazılmaz)
dotnet user-secrets set "Seed:AdminPassword" "<şifre>" --project src/KatalogSiparis.Api
dotnet user-secrets set "Seed:DefaultUserPassword" "<şifre>" --project src/KatalogSiparis.Api

dotnet run --project src/KatalogSiparis.Api --launch-profile https
```

Geliştirmede uygulama açılırken migration'ları uygular ve boş veritabanını örnek veriyle doldurur. Adresler: `https://localhost:7001/swagger`, `https://localhost:7001/health`. Seed kullanıcıları: `admin@`, `personel@`, `satis@`, `bayi@katalog.local`.

Swagger'da `POST /api/v1/auth/login` ile giriş yapıp yanıttaki `accessToken`'ı "Authorize" düğmesine yapıştırın. Yeni kullanıcıları yönetici uygulamadaki Yönetim → Kullanıcılar ekranından ekler.

Yeni migration: `dotnet ef migrations add <Ad> -p src/KatalogSiparis.Infrastructure -s src/KatalogSiparis.Api -o Persistence/Migrations`

## İlk kurulum

```
git clone https://github.com/Suaybhizar/katalog_siparis.git
cd katalog_siparis
flutter pub get
flutter run -d chrome
```

Android ve web platform dosyaları depoda hazır. Android cihazda çalıştırmak için telefonda USB hata ayıklamayı aç ve `flutter run` yaz. Windows'ta proje yolunda Türkçe karakter (ör. "Masaüstü") olmamalı; Android derlemesi böyle bir yolda durur.

## Çalıştırma

```
flutter run -d chrome                                   # API: https://localhost:7001/api/v1 (önce backend'i başlat)
flutter run -d chrome --dart-define=USE_FAKE_API=true   # örnek veri, sunucusuz (demo roller, şifre demo1234; köşede "ÖRNEK VERİ")
flutter run --dart-define=API_BASE_URL=https://<sunucu>/api/v1
```

## Testler ve CI

Barkod motoru kaynaktan derlendiği için `flutter test` bir C++ derleyicisi ister (Windows: Visual Studio, "Desktop development with C++"). İlk çalıştırma bu yüzden uzun sürer.

```
flutter analyze
flutter test
flutter test integration_test -d <android-cihaz-id>   # cihaz/emülatör gerekir, CI'da çalışmaz
```

`main` dalına her push ve pull request'te GitHub Actions üç iş çalıştırır (`.github/workflows/ci.yml`): Flutter (analyze + test), Android (imzasız release APK, demo bilgisi ve izin denetimi) ve backend (Release build, birim + entegrasyon testleri SQL Server servis konteyneriyle, güvenlik açığı taraması). Flutter sürümü CI'da 3.50.3'e sabitlenmiştir; yerelde de aynı sürüm kullanılır. Analizde hata, uyarı veya bilgi notu çıkarsa CI durur.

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
  features/orders/order_line_test.dart           Adet × birim fiyat, satır KDV'si, yuvarlama
  features/orders/cart_controller_test.dart      Sepet işlemleri, müşteri değişince fiyat, sipariş gönderme
  features/orders/order_flow_test.dart           Uçtan uca: müşteri seç → sepete ekle → gönder (telefon ve geniş ekran)
  core/auth_interceptor_test.dart                Bearer başlığı, 401'de tek yenileme, sonsuz döngü yok
  features/auth/auth_redirect_test.dart          Router koruması: girişsiz → /login, bayi müşteri seçimine giremez, dış yönlendirme yok
  features/auth/auth_controller_test.dart        Oturum yükleme/saklama, giriş/çıkış, eşzamanlı yenileme
  features/auth/login_flow_test.dart             Giriş ekranı, hata mesajı, buton kilidi, bayi arayüzü, çıkış
  features/offline/                              Yerel arama ve fiyat, eşitleme, çevrimdışı şeridi, çevrimdışı sipariş akışı
  features/orders/pending_orders_test.dart       Kuyruk: tekrar denemede tek sipariş, fiyat değişimi, kullanıcıya bağlılık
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
      domain/                Order, OrderLine (adet, KDV), OrderStatus, OrderRepository
      data/                  Fake ve Api repository
      application/           CartController (sepet), sepet satırları ve toplamlar, sipariş gönderme
      presentation/          Sepet, siparişler, sipariş detayı; sepete ekle, adet seçici, müşteri fiyatı
```

Diğer özellikler (`auth`, `pricing`, `imports`, `reports`, `offline`, `users`, `admin`) aynı düzeni kullanır.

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
- **Sepet ürün özetini ve adedi tutar:** Fiyatı sunucu çözer. Müşteri değişince sepetteki fiyatlar tek istekte yenilenir; yenilenene kadar sipariş gönderilemez.
- **Fiyat siparişe kopyalanır:** Gönderilen siparişin satırında birim fiyat ve müşteri adı saklanır; fiyat listesi sonradan değişse de eski siparişin tutarı değişmez.
- **Adet bazında giriş:** Satış adet bazındadır, koli zorunluluğu yoktur. Koli içi adet ve koli fiyatı yalnızca bilgi olarak gösterilir.
- **KDV satır bazında:** Her satırın KDV'si ayrı hesaplanıp yarım kuruş yukarı yuvarlanır, sonra toplanır; faturadaki satırlarla aynı sonucu verir.
- **Riverpod `Notifier` sepette:** Ekle, azalt, sil, adet gir işlemleri tek sınıfta toplanır ve `ProviderContainer` ile arayüzsüz test edilir.
- **`StatefulShellRoute`:** Her sekme kendi gezinme geçmişini korur; web'de her ekranın adresi vardır (`/cart`, `/orders/S-00001`).
- **Türkçe arama:** Dart'ın `toLowerCase()` metodu `I` harfini `ı` yerine `i` yapar. Arama metni ve ürün adı Türkçe kurala göre küçültülüp ASCII'ye indirilir, böylece "sampuan" "Şampuan"ı bulur.

## Teknoloji

Flutter, Riverpod (durum yönetimi), go_router (yönlendirme), Dio (HTTP), cached_network_image (ürün görselleri), image_picker (galeriden görsel seçme), flutter_zxing (barkod okuma, açık kaynak zxing-cpp motoru), drift (cihazdaki SQLite veritabanı: çevrimdışı katalog ve sipariş kuyruğu), gömülü fontlar (DM Serif Display, IBM Plex), intl + material_ui (Türkçe biçimler ve yerelleştirme).
