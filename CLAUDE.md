# CLAUDE.md — Katalog ve Sipariş Uygulaması

Bu dosya, Claude Code'un bu projede nasıl çalışacağını tanımlar. Her oturumun başında okunur.
Kurallar ile kullanıcının o anki isteği çelişirse kullanıcının isteği geçerlidir, ama çelişkiyi önce söyle.

---

## 1. Proje özeti

Aile şirketi (kozmetik toptan) için katalog ve sipariş sistemi.

- **İstemci:** Flutter uygulaması. Android telefon, Android tablet ve web'de çalışır.
- **Yönetim:** Ayrı uygulama yok. Yönetim ekranları aynı uygulamanın içinde, yönetici rolüyle açılır.
- **Sunucu:** ASP.NET Core 10 Web API (`net10.0`, LTS; bkz. `docs/DECISIONS.md` D-016). İleride şirket web sitesi de aynı API'yi kullanacak.
- **Veritabanı:** SQL Server, EF Core ile. Geliştirme veritabanı bilgisayardaki SQL Server 2025 Developer sunucusunda (`SUAYB`, SSMS 22 ile yönetilir); entegrasyon testleri LocalDB'de (D-043).
- **Amaç:** Gerçekten kullanılacak bir ürün + kullanıcının CV'sinde gösterilecek profesyonel bir proje.
- **Maliyet kuralı: her şey ücretsiz olmalı.** Projede kullanılan her paket, kütüphane, araç, servis, API ve barındırma ücretsiz olmalı (tercihen açık kaynak, ticari kullanıma uygun lisanslı: MIT, Apache 2.0, BSD vb.). Ücretli, deneme süreli, ticari kullanımda lisans ücreti isteyen veya ileride ücretliye dönebilecek bir şey önerme ya da ekleme. Bir paketin lisansı değişip ücretli olursa ücretsiz alternatifine geç (örnek: D-018). Ücretsiz seçenek gerçekten yoksa önce kullanıcıya sor.

---

## 2. Ortam

- Windows 11, Flutter 3.50.x stable, Dart 3.14.x. SDK: `C:\Users\Suayb\develop\flutter`
- Proje kökü: `C:\Users\Suayb\develop\katalog_siparis` (Flutter uygulaması kökte). Yolda Türkçe karakter olmamalı: Android derlemesi Windows'ta durur.
- Sunucu kodu: `backend/` klasörü (yoksa Faz 1'de oluştur)
- .NET SDK 11 (`net10.0` hedefini derler) + .NET 10 çalışma zamanı, SQL Server 2025 Developer (`SUAYB`, Windows kimlik doğrulaması, SSMS 22), SQL Server LocalDB (`MSSQLLocalDB`, yalnızca testler), Git, VS Code
- Bilgisayar: 8 GB RAM. **Docker kullanma**, aynı anda ağır süreçler başlatma.
- `build/`, `bin/`, `obj/`, `.dart_tool/` klasörleri `.gitignore`'da olmalı.
- Komutları kendin çalıştır (`flutter`, `dart`, `dotnet`, `git`). Uzun süren veya sistem genelini değiştiren komutlardan önce ne yapacağını söyle.

---

## 3. Mimari

### 3.1 Flutter (`lib/`)

```
lib/
  core/
    config/env.dart             # USE_FAKE_API (varsayılan false), API_BASE_URL (--dart-define)
    network/api_client.dart     # Dio + AuthInterceptor (token, 401'de yenileme); api_error.dart (ProblemDetails → mesaj)
    router/app_router.dart      # go_router, role göre yönlendirme koruması (auth_redirect.dart)
    router/app_shell.dart       # sekme kabuğu (NavigationBar / NavigationRail)
    theme/                      # app_colors, app_tokens, app_theme
    formatting/                 # para/KDV formatı, tarih (Europe/Istanbul)
    text/                       # Türkçe küçük harf, arama normalleştirme
    widgets/                    # ortak bileşenler
    storage/                    # flutter_secure_storage (token; web'de HttpOnly çerez, D-054)
    excel/                      # Excel indirme düğmesi ve kaydetme (D-055)
    database/                   # drift: cihazdaki veritabanı (yalnızca Android)
  features/<özellik>/
    domain/        # saf Dart modelleri + Repository arayüzü
    data/          # DTO (fromJson/toJson) + Fake...Repository + Api...Repository
    application/   # Riverpod sağlayıcıları
    presentation/  # ekranlar + widgets/
```

- Paketler: flutter_riverpod 2.x, go_router, dio, cached_network_image, flutter_secure_storage, intl, flutter_zxing (barkod, D-049), drift (çevrimdışı katalog ve sipariş kuyruğu, yalnızca Android, D-050).
  Tablo değişince: `dart run build_runner build`; `app_database.g.dart` commit'lenir.
- Özellikler: `auth`, `catalog`, `customers`, `pricing`, `cart`, `orders`, `offline`, `admin`, `app_update`.
- **Önce `Fake` repository ile çalışan ekran, sonra API bağlantısı.**

### 3.2 Backend (`backend/`) — Onion / Clean Architecture

```
backend/
  KatalogSiparis.sln
  src/
    KatalogSiparis.Domain/          # Entity'ler, enum'lar, iş kuralları. Hiçbir pakete bağımlı değil.
    KatalogSiparis.Application/     # CQRS (MediatR), DTO'lar, FluentValidation, arayüzler
    KatalogSiparis.Infrastructure/  # EF Core DbContext, migration'lar, repository'ler, dosya depolama, Excel
    KatalogSiparis.Api/             # Controller'lar, auth, middleware, Swagger
  scripts/                          # yedekleme ve geri yükleme denemesi (PowerShell)
  tests/
    KatalogSiparis.UnitTests/
    KatalogSiparis.IntegrationTests/  # WebApplicationFactory + ayrı LocalDB test veritabanı
```

- Kütüphaneler: EF Core (SqlServer), Mediator (martinothamar, MIT; MediatR yerine), FluentValidation, Serilog, Swashbuckle, ClosedXML (Excel), xUnit, AwesomeAssertions (FluentAssertions yerine). Gerekçe: `docs/DECISIONS.md` D-018.
- Paket sürümleri yalnızca `backend/Directory.Packages.props` içinde (merkezi paket yönetimi).
- API sürümü: `/api/v1/...`. Hatalar **ProblemDetails** formatında. Listelerde sayfalama: `?page=1&pageSize=20`.
- Ayarlar `appsettings.json`'da, **gizli değerler** `dotnet user-secrets` veya ortam değişkenlerinde.

---

## 4. İş kuralları

- Ürün anahtarı **barkod**. Görsel dosya adı barkoddur: `8690000000011.jpg`.
- Para için her zaman `decimal` (C#) kullan. Dart'ta tutarları API'den string/decimal olarak al, `double` ile hesap yapma; gerekirse kuruş cinsinden `int`.
- Fiyatlar **KDV hariç** saklanır. `VatRate` yüzde olarak (ör. 20). Ekranda "₺ + KDV", gerektiğinde KDV dahil tutar.
- KDV ve satır toplamı yuvarlaması: satır bazında, 2 hane, `MidpointRounding.AwayFromZero`.
- **Fiyat önceliği:** müşteriye özel ürün fiyatı → müşterinin fiyat listesi → genel liste.
- Sipariş satırında fiyat, KDV oranı ve ürün adı **sipariş anında kopyalanır** (sonradan fiyat değişse de sipariş bozulmaz).
- **Toplamları her zaman sunucu hesaplar.** İstemciden gelen fiyat/toplam asla kabul edilmez. `expectedGrandTotal` yalnızca karşılaştırılır: tutmazsa sipariş açılmaz (D-051).
- Sipariş durumları: Taslak → Gönderildi → Onaylandı → Hazırlanıyor → Sevk edildi → Teslim edildi. Teslimden önceki her aşamadan İptal. Geçersiz geçişler reddedilir, her geçiş geçmiş tablosuna yazılır.
- Sipariş numarası okunabilir olmalı: `SP-2026-000123`.
- Roller: **Admin, Personel, Satış Temsilcisi, Bayi.**
  - Admin: her şey.
  - Personel: ürün, müşteri görüntüleme; tüm siparişleri izler. Sipariş durumunu yalnızca **yönetici izniyle** değiştirir (D-057).
  - Satış Temsilcisi: kendi atanmış müşterileri adına sipariş; o müşterilerin siparişlerini izler. Bu siparişlerin durumunu yalnızca **yönetici izniyle** değiştirir (D-057).
  - İzin: Admin kullanıcı ekranından açar ve kapatır; ilerletme ve iptali birlikte kapsar. İzinsiz Personel ve Temsilci yalnızca kendi girdiği siparişi onaydan önce iptal edebilir. İzinle yapılan geçişte izni veren geçmişe yazılır.
  - Bayi: sadece kendi siparişleri ve kendi fiyatları. **Sepetle kendi adına sipariş verir**, sipariş durumunu izler ama **müdahale edemez**; tek istisna: kendi siparişini **Gönderildi** durumundayken (firma onaylamadan) iptal edebilir. "Kendi siparişi" bayinin müşteri kaydına ait her sipariştir; kimin girdiği önemli değildir. Bayi iskonto giremez (D-044).
- Tarihler veritabanında **UTC**, ekranda Europe/Istanbul.
- Silme işlemleri ürün, müşteri ve siparişte **soft delete** (`IsDeleted`, `DeletedAt`).

---

## 5. Veritabanı şeması (ilk sürüm)

Tüm tablolarda: `Id`, `CreatedAt`, `UpdatedAt`, `CreatedBy`, `UpdatedBy`. Ana tablolarda `IsDeleted`, `RowVersion` (eşzamanlılık).

| Tablo | Önemli alanlar |
|---|---|
| Users | Email (unique), PasswordHash, FullName, Role, IsActive, CustomerId (bayi ise), OrderStatusGrantedByUserId, OrderStatusGrantedAt, FailedLoginCount, LockoutEnd |
| RefreshTokens | UserId, SessionId, SessionStartedAt, TokenHash, ExpiresAt, RevokedAt, ReplacedByTokenHash |
| Brands | Name (unique) |
| Categories | Name, ParentId (alt kategori), SortOrder |
| Products | Barcode (unique), Name, BrandId, CategoryId, Unit, PackSize, VatRate, BasePrice, IsActive, ImageFileName |
| PriceLists | Name, IsDefault, ValidFrom, ValidTo |
| PriceListItems | PriceListId, ProductId, Price (unique: PriceListId+ProductId) |
| Customers | Code (unique), Title, TaxNumber, TaxOffice, Phone, Email, Address, City, PriceListId, SalesRepUserId, IsActive |
| CustomerProductPrices | CustomerId, ProductId, Price (unique: CustomerId+ProductId) |
| Orders | OrderNumber (unique), CustomerId, CreatedByUserId, Status, Note, SubtotalExVat, VatTotal, GrandTotal, SubmittedAt, IdempotencyKey (unique) |
| OrderItems | OrderId, ProductId, Barcode, ProductName, Quantity, UnitPriceExVat, VatRate, LineTotalExVat, LineVat |
| OrderStatusHistory | OrderId, FromStatus, ToStatus, ChangedByUserId, AuthorizedByUserId, ChangedAt, Note |
| ImportJobs | FileName, Type (Ürün/Fiyat), Status, TotalRows, SuccessRows, ErrorReport |
| AuditLogs | UserId, Action, Entity, EntityId, OldValues, NewValues, Ip, CreatedAt |

- İndeksler: Products.Barcode, Products.Name, Orders.CustomerId+Status, Orders.CreatedAt.
- Şema değişiklikleri **sadece EF Core migration** ile. Uygulanmış bir migration'ı düzenleme, yenisini ekle.
- Geliştirme için **seed verisi**: 1 admin, her rolden 1 kullanıcı, 3 marka, 5 kategori, 30 ürün, 2 fiyat listesi, 5 müşteri. Seed şifreleri sadece geliştirme ortamında, user-secrets'tan.

---

## 6. Yol haritası (fazlar)

Her fazı bitirmeden sonrakine geçme. Her fazın sonunda **Bitti Tanımı** maddelerini kontrol et ve `docs/PROGRESS.md`'yi güncelle.

| Faz | İçerik | Bitti tanımı |
|---|---|---|
| 0 | Hazırlık: mevcut kodu incele, `.gitignore`, `docs/PROGRESS.md`, `docs/DECISIONS.md`, README iskeleti | Mevcut durum raporu yazıldı, `flutter analyze` temiz |
| 1 | Backend iskeleti, katmanlar, DbContext, tablolar, ilk migration, seed, `/health` | `dotnet build` ve `dotnet test` geçiyor, veritabanı oluşuyor, Swagger açılıyor |
| 2 | Kimlik doğrulama: kayıt (sadece admin ekler), giriş, JWT + refresh token, roller, Flutter giriş ekranı ve token saklama | Rol bazlı yetki testleri geçiyor, token yenileme çalışıyor |
| 3 | Katalog: ürün listesi, arama, marka/kategori filtresi, sayfalama, ürün detayı, görseller | Flutter katalog API'den geliyor, telefon/tablet/web yerleşimi doğru |
| 4 | Müşteriler ve fiyatlandırma: müşteri CRUD, fiyat listeleri, müşteriye özel fiyat, fiyat çözümleme servisi | Fiyat önceliği birim testleriyle kanıtlandı |
| 5 | Sepet ve sipariş: sepet, sipariş oluşturma, idempotency, durum akışı, sipariş geçmişi | Çift gönderimde tek sipariş oluşuyor, geçersiz durum geçişi reddediliyor |
| 5B | Sipariş düzeltmeleri: bayiye sepet ve sipariş verme, sepette miktar **adet bazında** (koli zorunluluğu yok), bayi kendi siparişini onaydan önce iptal edebilir | Bayi kendi adına sipariş veriyor, başka müşteri adına veremiyor; bayi Gönderildi durumundaki kendi siparişini iptal edebiliyor, başka geçiş ve başkasının siparişi reddediliyor (testli) |
| 6 | Yönetim: ürün/fiyat yönetimi, Excel ile toplu ürün ve fiyat aktarımı (hata raporlu), görsel yükleme | Hatalı satırlı Excel'de rapor üretiliyor, geçerli satırlar aktarılıyor |
| 7 | Barkod okuma (flutter_zxing, D-049) ile ürün bulma ve sepete ekleme | Kamera izni yönetiliyor, web'de manuel giriş var |
| 8 | Çevrimdışı katalog (drift), senkronizasyon | İnternet yokken katalog açılıyor, sipariş kuyruğa alınıyor |
| 9 | Raporlar: günlük/aylık sipariş, müşteri bazlı satış, en çok satanlar | Yönetici panelinde grafikler |
| 10 | Sağlamlaştırma: güvenlik denetimi (Bölüm 8), performans, CI, Android release, README ve CV metni | Bölüm 8'deki tüm maddeler işaretli |
| 11 | Yönetici izniyle müdahale: Personel ve Satış Temsilcisinin sipariş durumu değişikliği yönetici iznine bağlanır (kalıcı yetki, D-057) | İzinsiz müdahale reddediliyor, izinli müdahale ve izni veren yönetici geçmişe yazılıyor (testli) |
| 12 | Uygulama içi güncelleme (GitHub Release) ve uluslararası güvenlik standartlarına uyum (OWASP ASVS/MASVS, NIST SSDF) | Güncelleme emülatörde kuruluyor, sahte ve bozuk paket reddediliyor; `docs/faz-12-plan.md` B1-B10 testle kapalı; CI yeşil |

---

## 7. Test stratejisi

- **Backend birim testleri:** fiyat çözümleme, KDV ve toplam hesabı, sipariş durum makinesi, validator'lar.
- **Backend entegrasyon testleri:** her endpoint için mutlu yol + yetkisiz (401) + yasak (403) + doğrulama hatası (400) + bulunamadı (404). Özellikle: bayi başka bayinin siparişini/fiyatını göremez.
- **Flutter:** her ekran için en az bir widget testi; sağlayıcılar için birim testi; Faz 5'ten sonra `integration_test` ile giriş → katalog → sepet → sipariş akışı.
- Hata düzeltirken önce hatayı yakalayan testi yaz, sonra düzelt.
- Bir adımı bitirmeden önce şunlar geçmeli:
  - `flutter analyze` ve `flutter test`
  - `dotnet build` ve `dotnet test` (backend değiştiyse)
- Testi geçirmek için testi silme, zayıflatma veya `skip` ekleme. Gerekirse sebebini söyleyip kullanıcıya sor.

---

## 8. Güvenlik kontrol listesi (OWASP API Top 10'a göre)

Her faz sonunda ilgili maddeleri kontrol et. Faz 10 ve 12'de hepsi denetlendi (2027-01-02); kanıtlar ve kabul edilen riskler: `docs/SECURITY.md`. Yeni kod bir maddeyi bozarsa kutuyu geri aç.

**Kimlik ve yetki**
- [x] Şifreler ASP.NET Core `PasswordHasher` ile hash'leniyor, düz metin hiçbir yerde yok
- [x] Başarısız girişte hesap geçici kilitleniyor; hata mesajı "e-posta veya şifre hatalı" (hangisi olduğunu söylemez)
- [x] Access token kısa ömürlü (15 dk) ve oturuma bağlı: oturum kapanınca hemen geçersiz (D-060); refresh token rotasyonlu ve veritabanında hash'li, oturum en fazla 30 gün
- [x] Şifre en az 10 karakter, yaygın şifreler reddedilir; kullanıcı şifresini kendisi değiştirir (D-061)
- [x] Her endpoint'te `[Authorize]` + rol/politika; **nesne bazlı yetki** (bayi sadece kendi kaydı) sorguda uygulanıyor
- [x] Flutter'da rol kontrolü sadece arayüz içindir; asıl kontrol sunucuda

**Veri ve girdi**
- [x] Tüm girdiler FluentValidation ile doğrulanıyor; DTO'lar sadece izinli alanları kabul ediyor (mass assignment yok)
- [x] Ham SQL yok; zorunluysa parametreli
- [x] Fiyat, toplam, KDV istemciden alınmıyor
- [x] Dosya yükleme: uzantı + içerik türü + boyut sınırı (görsel 2 MB, Excel 5 MB), dosya adı sunucuda üretiliyor
- [x] Sayfalama üst sınırı var (`pageSize` en fazla 100)

**Altyapı**
- [x] Gizli anahtarlar (JWT key, bağlantı dizesi) repoda yok; `git log` ile geçmişte de yok
- [x] Üretimde veritabanı bağlantısı şifreli; API en az yetkili hesapla bağlanır (`app-login.ps1`)
- [x] HTTPS zorunlu, HSTS, güvenlik başlıkları (X-Content-Type-Options, X-Frame-Options vb.)
- [x] CORS sadece izinli adresler
- [x] Rate limiting (ASP.NET Core yerleşik): giriş endpoint'inde sıkı
- [x] Üretimde hata detayı/stack trace dönmüyor; Swagger sadece geliştirmede
- [x] Loglarda şifre, token, TCKN/VKN gibi kişisel veri yok

**İstemci**
- [x] Token `flutter_secure_storage`'da; `SharedPreferences`'ta değil
- [x] Uygulama içine gömülü gizli anahtar yok
- [x] Android release: `minifyEnabled`, imzalama anahtarı repoda değil

**Bağımlılıklar**
- [x] `dotnet list package --vulnerable` temiz
- [x] `flutter pub outdated` gözden geçirildi
- [x] CI eylemleri commit SHA'sına sabit, izinleri salt okunur

**KVKK** (müşteri verisi kişisel veri içerir)
- [x] Sadece gerekli kişisel veri toplanıyor
- [x] Silme/anonimleştirme mümkün
- [x] Kişisel veriye erişim AuditLogs'a yazılıyor

---

## 9. Kullanıcının aklına gelmeyebilecek konular

Uygun fazda bunları gündeme getir, kendiliğinden büyük kapsam ekleme; önce sor.

- **Yedekleme:** SQL Server için otomatik yedek betiği ve geri yükleme denemesi.
- **Loglama ve izleme:** Serilog ile dosyaya log, `/health` endpoint'i, istek kimliği (correlation id).
- **Hata yönetimi:** global exception middleware, Flutter'da kullanıcı dostu hata mesajları ve yeniden deneme.
- **Çift tıklama:** sipariş gönder butonunda idempotency anahtarı ve butonun kilitlenmesi.
- **Eşzamanlılık:** iki yönetici aynı ürünü düzenlerse `RowVersion` ile çakışma uyarısı.
- **Performans:** görselleri küçük boyutta sun (thumbnail), listelerde sayfalama, N+1 sorgu kontrolü.
- **Erişilebilirlik:** yeterli kontrast, dokunma alanları en az 48 dp, büyük yazı tipinde bozulmayan ekranlar.
- **Türkçe:** para formatı `₺1.234,56`, Türkçe karakterli aramada büyük/küçük harf (İ/ı) sorunu.
- **CI:** GitHub Actions ile her push'ta build + test + analyze.
- **Sürümleme:** `pubspec.yaml` version ve CHANGELOG.
- **Android dağıtımı:** Google Play yok. İlk kurulum elden, sonrakiler uygulama içinden (D-059, `docs/KURULUM.md`). Sürüm yalnızca `dart run tool/bump_version.dart <x.y.z>` ile artırılır; `main`'e push yeni sürümü yayınlar.
- **Barındırma:** seçenekler ve kurulum adımları `docs/DEPLOYMENT.md` içinde; canlı kurulum yapılmadı.
- **GİB fatura uygulaması** ayrı bir projedir; bu repoya ekleme. İleride sipariş → fatura aktarımı için sadece API sözleşmesi düşünülebilir.

---

## 10. Açık sorular (ilgili faza gelince kullanıcıya sor)

- Stok takibi yapılacak mı? Stok yoksa sipariş engellenecek mi?
- Minimum sipariş tutarı var mı? (Koli zorunluluğu **yok**, satış adet bazında: 2026-12-23, D-044.)
- ~~Personel ve Satış Temsilcisinin durum müdahalesi için "yönetici izni" nasıl işleyecek?~~ **Yanıtlandı (2027-01-01):** Admin kullanıcıya kalıcı yetki verir; müdahale başına onay yok (D-057).
- ~~İskonto (yüzde/tutar) satır bazında mı, sipariş bazında mı?~~ **Yanıtlandı (2026-12-17):** satır bazında yüzde (D-035). Kimin, en fazla yüzde kaç verebileceği Faz 5'te sorulacak.
- ~~Bayiler kendileri mi sipariş verecek?~~ **Yanıtlandı, sonra değişti (2026-12-23):** evet, bayi sepetle kendi adına sipariş verir (D-044, D-028'in yerine).
- Siparişler e-posta/WhatsApp ile bildirilecek mi?
- ~~Ürün listesi şu an hangi formatta (Excel sütunları)?~~ **Yanıtlandı (2026-12-24):** hazır liste yok; uygulama şablon indirir, fiyatlar KDV hariç, kayıtlı barkod güncellenir, bilinmeyen marka/kategori satır hatasıdır (D-047).

---

## 11. Çalışma şekli

1. **Planla:** Her görev için önce kısa bir plan yaz (hangi dosyalar, hangi testler). Büyük görevlerde planı onaylat.
2. **Küçük adımlar:** Bir seferde tek özellik veya tek katman. Her adım çalışır durumda bitmeli.
3. **Doğrula:** Bölüm 7'deki komutları çalıştır. Hata varsa düzelt, sonra devam et.
4. **Kaydet:** Her anlamlı adımda Türkçe, açıklayıcı bir commit öner ve kullanıcı onaylarsa commit at.
   Biçim: `feat(catalog): marka filtresi eklendi`, `fix(orders): KDV yuvarlama hatası`, `test(...)`, `docs(...)`.
5. **Kayıt tut:**
   - `docs/PROGRESS.md`: faz durumu, yapılanlar, sıradaki adım. Her oturumun sonunda güncelle.
   - `docs/DECISIONS.md`: önemli teknik kararlar ve nedeni (kullanıcı bunu CV'de anlatacak).
   - README'deki "Durum" listesi.
6. **Oturum başında:** `docs/PROGRESS.md`'yi oku ve kaldığın yerden devam et.
7. Kod adları İngilizce; arayüz metinleri Türkçe; yorumlar kısa.
8. Yeni ekranlar telefon, tablet ve geniş ekranda çalışmalı (`LayoutBuilder`).
9. `const` yapıcılar, `flutter_lints`. Yeni ThemeData alt temalarında sürüm uyumsuzluğu riski var; stili mümkünse doğrudan widget'a ver.
10. Bir kütüphane eklemeden önce neden gerektiğini söyle; ücretli veya bakımı bırakılmış paket ekleme.

---

## 12. Yasaklar ve onay gerektirenler

Şunları **kullanıcıya sormadan yapma**:
- Veritabanını silmek, tabloları düşürmek, `dotnet ef database drop`
- Uygulanmış migration'ları silmek veya düzenlemek
- `git push --force`, `git reset --hard`, branch silmek
- Proje dışındaki klasörlerde dosya değiştirmek
- Gizli anahtar, şifre veya kişisel veri içeren bir dosyayı commit'lemek
- Ücretli bir servise kayıt veya API anahtarı gerektiren entegrasyon

Hiçbir zaman:
- `.env`, `appsettings.*.json` içindeki gerçek gizli değerleri okuyup yazdırma
- Testleri geçirmek için testi silme veya devre dışı bırakma
- Güvenlik kontrolünü "sonra yapılır" diye atlama
- Ücretli (veya ticari kullanımda ücretli lisanslı) bir paket, araç ya da servis eklemek veya önermek (§1 maliyet kuralı)

---

## 13. Komut özeti

```bash
# Flutter
flutter pub get
flutter analyze
flutter test
flutter run -d chrome                                    # gerçek API (önce backend'i başlat)
flutter run -d chrome --dart-define=USE_FAKE_API=true    # örnek veri, sunucusuz
flutter run -d <android-cihaz-id>
flutter build apk --release --dart-define=API_BASE_URL=https://<sunucu>/api/v1   # imzasız; yayını CI yapar
dart run tool/bump_version.dart 0.13.0                   # yeni sürüm: docs/KURULUM.md §2
flutter build web --release --csp --no-web-resources-cdn --dart-define=API_BASE_URL=https://<sunucu>/api/v1

# Backend
cd backend
dotnet build
dotnet test
dotnet run --project src/KatalogSiparis.Api
dotnet ef migrations add <Ad> -p src/KatalogSiparis.Infrastructure -s src/KatalogSiparis.Api
dotnet ef database update -p src/KatalogSiparis.Infrastructure -s src/KatalogSiparis.Api
dotnet user-secrets set "Jwt:Key" "<uzun-rastgele-deger>" --project src/KatalogSiparis.Api
dotnet list package --vulnerable
```

Flutter'ı API'ye bağlamak:
`flutter run -d chrome --dart-define=API_BASE_URL=https://localhost:7001/api/v1`
(Android emülatörde localhost yerine `10.0.2.2` kullan.)

---

## 14. Token tasarrufu

- İşe başlamadan önce yalnızca görevle ilgili özellik klasörünü oku; tüm `lib/` veya `backend/` klasörünü tarama.
- `docs/PROGRESS.md` uzun: oturum başında sadece en üstteki durum ve "sıradaki adım" kısmını oku, tamamını okuma.
- Dart biçimlendirmesi otomatik (`tool/hooks/format_edited.dart` hook'u). Kodu elle biçimlendirmeye uğraşma.
- Lint düzeltmeleri için `analiz-duzeltici`, Flutter widget testleri için `test-yazici` alt ajanlarını kullan (ucuz model).
- Komut çıktısında sadece hata satırlarını özetle; uzun logu tekrar yazma.
- Değişiklik sonunda `/kontrol` çalıştır. Yeni Flutter özelliği için `/yeni-ozellik` kullan.
