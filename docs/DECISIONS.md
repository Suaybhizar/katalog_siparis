# Teknik kararlar

Önemli teknik kararlar ve nedenleri. Yeni kararlar en alta eklenir; eski bir karar değişirse silinmez, yeni kayıtta "X'in yerini alır" diye belirtilir.

---

## D-001 · Repository arayüzü `domain` katmanında
**Tarih:** 2026-12-15
**Karar:** `ProductRepository`, `CustomerRepository`, `OrderRepository` arayüzleri `domain/`, uygulamaları (`Fake…`, `Api…`) `data/` içinde.
**Neden:** Uygulama katmanı verinin örnek veriden mi API'den mi geldiğini bilmez. Testlerde sahte repository vermek tek satırdır.

## D-002 · JSON dönüşümü `data` katmanında (DTO)
**Tarih:** 2026-12-15
**Karar:** `fromJson` domain modelinde değil, `*_dto.dart` içinde (`ProductDto.fromJson(...).toDomain()`).
**Neden:** API alan adları değişirse yalnızca DTO değişir; model ve ekranlar etkilenmez.

## D-003 · Flutter'da para kuruş cinsinden `int`
**Tarih:** 2026-12-15
**Karar:** Tutarlar `priceKurus` gibi `int` alanlarda tutulur; ekranda `formatKurus` ile `₺1.234,56` olur.
**Neden:** `double` ile 0,1 + 0,2 ≠ 0,3; sipariş toplamlarında kuruş farkı kabul edilemez. Sunucu tarafında karşılığı `decimal`.

## D-004 · KDV satır bazında yuvarlanır
**Tarih:** 2026-12-15
**Karar:** Her satırın KDV'si ayrı hesaplanıp 2 haneye, yarım kuruş yukarı (`AwayFromZero`) yuvarlanır, sonra toplanır.
**Neden:** Faturadaki satırlarla kuruşu kuruşuna aynı toplam. Asıl hesap sunucuda yapılacak (CLAUDE.md §4).

## D-005 · Fiyat önceliği saf Dart'ta, sonra sunucuda
**Tarih:** 2026-12-15
**Karar:** `CustomerPricing.resolve`: müşteriye özel fiyat → müşterinin fiyat listesi → genel fiyat.
**Neden:** Flutter'dan bağımsız, arayüzsüz test edilir. Backend geldiğinde aynı kural sunucuda uygulanacak ve bağlayıcı olan sunucu sonucu olacak.

## D-006 · Sepet yalnızca barkod → koli sayısı tutar
**Tarih:** 2026-12-15
**Karar:** Fiyat sepette saklanmaz; `cartLinesProvider` seçili müşteriye göre hesaplar.
**Neden:** Müşteri değişince sepet fiyatları kendiliğinden güncellenir; eski fiyat sepette kalmaz.

## D-007 · Fiyat siparişe kopyalanır
**Tarih:** 2026-12-15
**Karar:** Sipariş satırında birim fiyat, KDV oranı ve ürün adı sipariş anında saklanır.
**Neden:** Fiyat listesi sonradan değişse de eski siparişin tutarı değişmez.

## D-008 · Koli bazında giriş
**Tarih:** 2026-12-15
**Karar:** Sepete koli eklenir; adet = koli × koli içi. Koli bilgisi olmayan ürün 1 adetlik koli sayılır.
**Neden:** Toptan satış koliyle yapılır.

## D-009 · Riverpod `Notifier` ile sepet
**Tarih:** 2026-12-15
**Karar:** Ekle/azalt/sil/adet gir işlemleri tek `CartController` sınıfında.
**Neden:** `ProviderContainer` ile arayüzsüz test edilebilir.

## D-010 · Özellikler arası bağlantı yuvalarla
**Tarih:** 2026-12-15
**Karar:** Katalog, sipariş kodunu import etmez; `CatalogScreen(cardActionBuilder:, cardPriceBuilder:)` gibi yuvalar `app_router.dart` içinde doldurulur.
**Neden:** Özellikler arasında döngüsel bağımlılık oluşmaz.

## D-011 · `StatefulShellRoute` ile sekmeler
**Tarih:** 2026-12-15
**Karar:** Katalog / Sepet / Siparişler sekmeleri; telefonda `NavigationBar`, 600 px üstünde `NavigationRail`.
**Neden:** Her sekme kendi geçmişini korur; web'de her ekranın adresi vardır.

## D-012 · `--dart-define` ile sahte/gerçek API
> **Kısmen değişti (2027-01-01):** varsayılan artık gerçek API (D-058).
**Tarih:** 2026-12-15
**Karar:** `USE_FAKE_API` (varsayılan `true`) ve `API_BASE_URL`, `lib/core/config/env.dart` içinde.
**Neden:** Backend olmadan geliştirme ve demo; CI'da ek ayar gerekmez.

## D-013 · Türkçe arama normalizasyonu
**Tarih:** 2026-12-15
**Karar:** `normalizeForSearch` metni Türkçe kurala göre küçültüp ASCII'ye indirir.
**Neden:** Dart'ın `toLowerCase()` metodu `I` harfini `ı` yerine `i` yapar; sahada "sampuan" yazan "Şampuan"ı bulmalı.

## D-014 · Gömülü fontlar
**Tarih:** 2026-12-15
**Karar:** DM Serif Display ve IBM Plex `assets/fonts` altında; paketle internetten çekilmez.
**Neden:** Çevrimdışı tutarlı görünüm, testlerde ağ isteği yok.

## D-015 · `material_ui` paketine gerçek geçiş
**Tarih:** 2026-12-15
**Karar:** Flutter 3.50'de kullanım dışı kalan `package:flutter/material.dart` yerine `package:material_ui/material_ui.dart`; `flutter_localizations` kaldırıldı.
**Neden:** Uyarıyı `// ignore` ile susturmak yerine kodu Flutter'ın yeni yapısına taşımak; eski import ileride kaldırılacak.

## D-016 · Backend .NET 10 LTS ile yazılacak
**Tarih:** 2026-12-16
**Karar:** ASP.NET Core 10, hedef çerçeve `net10.0`. (CLAUDE.md'deki ".NET 8" ifadesinin yerini alır.)
**Neden:** .NET 8'in desteği 10 Kasım 2026'da bitti, artık güvenlik yaması almıyor. .NET 10 uzun süreli destekli (LTS, Kasım 2028'e kadar). Bilgisayarda .NET 10 çalışma zamanı ve onu derleyebilen SDK 11 zaten kurulu, ek kurulum gerekmiyor. .NET 11 daha yeni ama kısa süreli destekli (STS).

## D-017 · Flutter `core/` klasör adları korunuyor
**Tarih:** 2026-12-16
**Karar:** `core/config`, `core/formatting`, `core/text`, `core/widgets` olduğu gibi kalır; CLAUDE.md'deki `core/utils` yerine bunlar kullanılır. `core/storage` Faz 2'de token saklama için eklenecek.
**Neden:** Adlar içeriği daha net anlatıyor; taşımak davranış değiştirmeden çok sayıda import ve test değişikliği getirirdi.

## D-018 · MediatR yerine Mediator, FluentAssertions yerine AwesomeAssertions
**Tarih:** 2026-12-16
**Karar:** CQRS için `Mediator` (martinothamar, MIT, kaynak üreteçli); testlerde `AwesomeAssertions` (Apache 2.0). CLAUDE.md'deki MediatR ve FluentAssertions'ın yerini alır.
**Neden:** MediatR 13+ ticari lisans anahtarı istiyor, FluentAssertions 8+ ticari kullanımda ücretli. Proje bir şirketin ticari ürünü olacağı için maliyet kuralına (§1) takılıyorlar. Eski ücretsiz sürümler (MediatR 12, FA 7) güncelleme almıyor. Seçilen iki paket aynı yazım şeklini koruyor, bakımı sürüyor; Mediator ayrıca çalışma anında yansıma (reflection) yerine derleme anında kod ürettiği için daha hızlı.

## D-019 · Seed verisi `HasData` ile değil, açılışta çalışan seeder ile
**Tarih:** 2026-12-16
**Karar:** `DevelopmentSeeder` yalnızca `Database:MigrateAndSeedOnStartup=true` iken (geliştirme ve test) çalışır; veritabanı boşsa doldurur, doluysa bir şey yapmaz. Örnek veri ayrı ve saf bir sınıfta (`SeedData`), birim testle doğrulanır.
**Neden:** `HasData` verisi migration dosyalarına gömülür; kullanıcı şifre hash'leri ve geliştirme verisi üretim migration'larına girerdi. Seed şifreleri user-secrets'tan okunur, yoksa kullanıcılar oluşturulmaz.
**Güncelleme (2026-12-16):** Seed yalnızca `Development` ortamında çağrılır; başka ortamda bayrak açık olsa da yalnızca migration çalışır (testli). Seed iki bağımsız parçadır: katalog yalnızca veritabanı boşsa yüklenir, seed kullanıcıları ise eksikse her açılışta eklenir. Böylece şifreler user-secrets'a sonradan girildiğinde kullanıcılar oluşur.

## D-020 · Enum'lar veritabanında metin olarak saklanır
**Tarih:** 2026-12-16
**Karar:** `Role`, `Status`, `Type` gibi enum sütunları `nvarchar` (`"Submitted"`), sayı değil.
**Neden:** SQL ile rapor alan ya da veritabanına bakan biri değerleri doğrudan okuyabilir; enum'a araya yeni değer eklemek eski kayıtların anlamını kaydırmaz. Boyut farkı bu ölçekte önemsiz.

## D-021 · Merkezi paket yönetimi ve uyarı = hata
**Tarih:** 2026-12-16
**Karar:** Tüm NuGet sürümleri `Directory.Packages.props` içinde; ortak ayarlar (`net10.0`, nullable, analiz düzeyi, `TreatWarningsAsErrors`) `Directory.Build.props` içinde. EF'nin ürettiği migration kodu analizden muaf (`Migrations/.editorconfig`).
**Neden:** Altı projede aynı paketin farklı sürümleri olamaz; sürüm yükseltmek tek satır. Uyarıların hata sayılması, küçük sorunların birikmesini baştan engeller.

## D-022 · Soft delete global sorgu filtresiyle; bağlı kayıtlar da filtrelenir
**Tarih:** 2026-12-16
**Karar:** `ISoftDeletable` olan tablolarda (Product, Customer, Order) silme, `AuditableEntityInterceptor` tarafından `IsDeleted=true` güncellemesine çevrilir ve global sorgu filtresi bu kayıtları gizler. Siparişin satırları ve durum geçmişi, ürünün liste fiyatları, müşterinin özel fiyatları da aynı filtreyle gizlenir. Sipariş satırları ürün silinince gizlenmez (bilgiler satıra kopyalanmıştır). Tüm yabancı anahtarlarda zincirleme silme kapalı (`Restrict`).
**Neden:** Silinen kaydın geçmişi (eski siparişler, denetim) bozulmaz; bağlı kayıtlarda filtre olmazsa EF, üst kaydı `null` dönen tutarsız sonuçlar üretebilir.

## D-023 · Seed barkodları geçerli EAN-13
**Tarih:** 2026-12-16
**Karar:** Seed ürünlerinin barkodu `8690000000NN` + doğru kontrol hanesi (ör. `8690000000012`). Doğrulama `Domain/Common/Ean13` içinde.
**Neden:** Flutter örnek verisindeki barkodların (`8690000000011` vb.) kontrol hanesi geçersiz; bunu birim test yakaladı. Gerçek ürün barkodları geçerli EAN-13 olacağı ve Faz 6'da Excel aktarımı barkodu doğrulayacağı için seed de geçerli olmalı. Flutter örnek verisi Faz 3'te API'ye geçilince kullanılmayacak.

## D-024 · Silinmiş kayıt aynı benzersiz anahtarla eklenince geri getirilir
**Tarih:** 2026-12-16
**Karar:** Ürün (barkod) ve müşteri (müşteri kodu) eklemesi tek bir yerden yapılır: Application katmanındaki `ProductRegistrationService` ve `CustomerRegistrationService`. Faz 6'daki Excel aktarımı da aynı servisleri kullanacak.
- Aynı anahtarla **silinmiş** kayıt varsa yeni kayıt açılmaz. Eski kayıt geri getirilir (`IsDeleted=false`, `DeletedAt=null`), gönderilen bilgilerle güncellenir ve işlem AuditLogs'a `"Geri getirildi"` olarak yazılır.
- Aynı anahtarla **aktif** kayıt varsa 409 Conflict + ProblemDetails döner, Türkçe mesajla ("Bu barkodla kayıtlı bir ürün zaten var.").
- Benzersiz indeksler kalır; asıl kontrol kodda, indeks son güvenlik ağıdır. Eşzamanlı iki istekte SQL Server'ın indeks hatası (2601/2627) `AppDbContext`'te `UniqueConstraintException`'a, serviste 409'a çevrilir. Aynı silinmiş kaydı iki istek birden geri getirirse `RowVersion` çakışması da 409 olur.
- Ürünle veya müşteriyle birlikte gizlenen liste fiyatları ve müşteriye özel fiyatlar silinmemişti; geri getirmede olduğu gibi geri gelir. Kaç fiyatın geri geldiği denetim kaydına yazılır. Gerekirse yönetim ekranından düzeltilir (Faz 4/6).
- Müşteri denetim kaydına VKN/TCKN, telefon, e-posta ve adres yazılmaz; yalnızca dolu olup olmadıkları yazılır (KVKK).

**Neden:** Soft delete'li bir ürünü aynı barkodla yeniden eklemek, benzersiz indeks yüzünden kullanıcıya anlamsız bir 500 hatası gösteriyordu. Barkod ürünün kimliği olduğu için aynı barkodlu ikinci bir satır açmak da yanlış olurdu: eski siparişler ve fiyatlar aynı ürüne bağlı kalmalı. Kontrolün tek serviste olması, API ile Excel aktarımının farklı davranmasını engeller. Kontrolü yalnızca koda bırakmak da yeterli değil: kontrol ile kaydetme arasında başka bir istek araya girebilir. İndeks bu yüzden kalıyor.

## D-025 · JWT (15 dk) + rotasyonlu refresh token, tekrar kullanım tespiti
**Tarih:** 2026-12-16
**Karar:**
- Access token: HMAC-SHA256 imzalı JWT, 15 dakika. İçinde kullanıcı kimliği, rol ve bayide müşteri numarası. İmza anahtarı (`Jwt:Key`, en az 32 bayt) yalnızca user-secrets / ortam değişkeninde; yoksa veya kısaysa API açılmaz.
- Refresh token: 32 rastgele bayt, 14 gün. Veritabanında yalnızca SHA-256 hash'i tutulur (rastgele ve uzun olduğu için yavaş hash gerekmez). Her yenilemede eskisi iptal edilir, yerine yenisi verilir (rotasyon). Rotasyonla değiştirilmiş bir token tekrar gelirse çalınmış sayılır ve kullanıcının bütün oturumları kapatılır (30 sn tolerans: D-029). Yenileme koşullu tek SQL güncellemesiyle yapılır; aynı token'la eşzamanlı iki istekten yalnızca biri kazanır.
- Giriş: hatanın sebebi söylenmez ("E-posta veya şifre hatalı."); kullanıcı yokken de hash doğrulanır (yanıt süresinden e-posta tahmin edilemesin). 5 hatada 15 dk kilit; sayaç tek SQL güncellemesiyle artar. Giriş ucunda IP başına rate limiting (5/dk).
- Tüm controller'lar varsayılan olarak kimlik ister (`MapControllers().RequireAuthorization()`); anonim uçlar `[AllowAnonymous]` ile açılır. Fallback policy denendi ama eşleşmeyen adreslere de uygulanıp 404'leri 401'e çevirdiği için bırakıldı.
- Pasifleştirme, rol/müşteri değişikliği ve şifre sıfırlama kullanıcının refresh token'larını iptal eder. Elindeki access token en fazla 15 dakika daha geçerli kalır; bu süre kısa ömür seçiminin bilinçli bedeli.
- Denetim alanlarına (`CreatedBy`) e-posta değil `user:{id}` yazılır. Giriş olayları AuditLogs'a kullanıcı kimliği ve IP ile yazılır; şifre, token, e-posta yazılmaz.
- Flutter: `core/network/api_client.dart`, token'ı okumak ve yenilemek için auth özelliğinin sağlayıcısını import eder (core → feature). API istemcisinin oturumu bilmesi gerektiği için kabul edilen tek istisna. `/auth` uçları interceptor'sız ayrı bir Dio kullanır; yenileme isteği kendini tetikleyemez.
**Neden:** Kısa ömürlü access token sunucuda oturum tutmadan ölçeklenir; çalınırsa zarar penceresi küçüktür. Rotasyon ve tekrar kullanım tespiti, uzun ömürlü refresh token'ın çalınma riskini sınırlar (OWASP önerisi). Kontrollerin tek SQL güncellemesiyle yapılması, eşzamanlı isteklerde sayaç kaybını ve çift yenilemeyi önler.
**Not:** JwtBearer dolaylı olarak `Microsoft.Bcl.Cryptography` 10.0.2'yi getiriyordu (yüksek önemli güvenlik açığı, GHSA-jhxf-6qff-p2jg). `Directory.Packages.props`'ta dolaylı sürüm sabitleme açıldı ve 10.0.16'ya sabitlendi.

## D-026 · Token her platformda flutter_secure_storage'da
**Tarih:** 2026-12-16
**Karar:** Oturum (token'lar + kullanıcı özeti) Android, tablet ve web'de `flutter_secure_storage` ile saklanır. Web için HttpOnly çerez akışı şimdilik yapılmadı.
**Neden:** Android'de Keystore ile güvenli. Web'de paket tarayıcı deposunu WebCrypto ile şifreler, ama sayfada bir XSS açığı olursa saldırgan kodu token'a erişebilir. HttpOnly çerez bu riski kaldırır ama CSRF koruması ve sunucuda ikinci bir giriş akışı gerektirir; Faz 2'yi belirgin büyütürdü. Risk; kısa ömürlü access token, refresh token rotasyonu ve tekrar kullanımda bütün oturumların kapanmasıyla azaltıldı. Faz 10'daki güvenlik denetiminde web için çerez yeniden değerlendirilecek.

## D-027 · Kullanıcı yönetim ekranı Faz 6'da
**Tarih:** 2026-12-16
**Karar:** Faz 2'de yalnızca `/api/v1/users` API'si (Admin) yazıldı: listeleme, ekleme, güncelleme, şifre sıfırlama. Flutter'daki yönetim ekranı Faz 6'da diğer yönetim ekranlarıyla birlikte yapılacak; o zamana kadar kullanıcılar Swagger'dan eklenir. Kendi kendine kayıt yok.
**Neden:** Faz 2'nin konusu kimlik doğrulama; yönetim ekranları (ürün, fiyat, kullanıcı) aynı tablo/form bileşenlerini paylaşacağı için birlikte yapmak tekrar etmeyi önler. Admin kendini pasif yapamaz ve rolünü değiştiremez; böylece sistem yöneticisiz kalamaz.

## D-028 · Bayi sipariş vermez, yalnızca görüntüler
> **Geçersiz (2026-12-23):** yerine D-044 geçti; bayi artık kendi adına sipariş verir.
**Tarih:** 2026-12-16
**Karar:** Bayi katalogu, kendi fiyatlarını ve kendi siparişlerini görür; sipariş vermez. Siparişi Admin, Personel veya Satış Temsilcisi girer (`CanPlaceOrders` politikası). Flutter'da bayiye Sepet sekmesi, müşteri seçimi ve "sepete ekle" gösterilmez; müşterisi kendi kaydına sabitlenir. (CLAUDE.md §10'daki açık soru, kullanıcı kararı.)
**Neden:** Kullanıcı kararı. Arayüzdeki gizleme yalnızca görünüm içindir; Faz 5'te sipariş uçları `CanPlaceOrders` politikasıyla, bayinin yalnızca kendi kayıtlarını görmesi ise sorgu içinde (nesne bazlı yetki) sunucuda uygulanacak.
**Not:** Kullanıcı onayladı (2026-12-16): Personel tüm müşteriler adına sipariş girer (Satış Temsilcisi yalnızca kendi atanmış müşterileri adına; bu kontrol Faz 5'te sorguda). Politikaların kapsadığı roller `PolicyTests` ile sabitlendi.

## D-029 · Refresh token tekrar kullanımında 30 sn tolerans (çoklu sekme)
**Tarih:** 2026-12-16
**Karar:**
- Sunucu: rotasyonla değiştirilmiş bir refresh token, değiştirildikten sonraki **30 saniye içinde** tekrar gelirse yalnızca 401 döner; oturumlar kapatılmaz, AuditLogs'a çalınma kaydı yazılmaz. 30 saniyeden sonra gelirse D-025'teki davranış sürer: kullanıcının bütün oturumları kapatılır ve "Yenileme anahtarı tekrar kullanıldı" kaydı yazılır. Süre `AuthService.RefreshReuseGracePeriod` sabitinde.
- Flutter: yenilemeden önce depodaki oturuma bakılır; bellektekinden farklı ve süresi dolmamış bir oturum varsa (başka sekme yenilemiş) ağ isteği yapılmadan o kullanılır. Sunucu yenilemeyi reddederse kısa bir beklemeden (500 ms; diğer sekme yanıtını henüz yazmamış olabilir) sonra depoya bir kez daha bakılır; daha yeni oturum varsa o kullanılır, yoksa çıkış yapılır.
**Neden:** Web'de sekmeler aynı depoyu (`flutter_secure_storage` → tarayıcı deposu) paylaşır ama bellekteki oturum durumunu paylaşmaz. İki sekme aynı anda yenileyince biri kazanıyor, diğerinin isteği "çalınmış token" sayılıp kullanıcının bütün oturumlarını (telefon dahil) kapatıyordu. Test sırasında aynı sorunun tek sekmede de olduğu görüldü: aynı token'la eşzamanlı yenilemede kaybeden istek, kazananın yeni oturumunu da kapatıyordu.
**Güvenlik bedeli:** Çalınan eski token 30 saniye içinde kullanılırsa saldırgan yeni token alamaz (yalnızca 401), ama çalınma o an tespit edilmez; tespit 30 saniyeden sonraki tekrarlara kalır. Pencere kısa ve saldırgana erişim vermediği için kabul edildi. Alternatif (eski token'a aynı yeni token'ı tekrar vermek) saldırgana da geçerli token verirdi; reddedildi.

## D-030 · Para JSON'da metin olarak gider ("89.90")
**Tarih:** 2026-12-17
**Karar:** API, para alanlarını (`price`, `basePrice`) her zaman iki ondalık haneli, noktalı, metin olarak döner: `"75.00"`. Bunu `MoneyJsonConverter` yapar ve yalnızca para alanlarına uygulanır. KDV oranı (`vatRate`) sayı olarak kalır. Flutter `parseMoneyToKurus` ile metni hane hane okuyup kuruşa (`int`) çevirir. Sayı gelirse önce metne çevrilir, `double` ile çarpma yapılmaz. İkiden fazla ondalık hane, bilimsel gösterim veya bozuk değer hata verir; tutar sessizce yuvarlanmaz.
**Neden:** JSON sayıları Dart'ta `double` olur. `0.29 * 100 = 28.999…` gibi kayıplar kuruş farkına dönüşür. Metin, C# `decimal` değerini kayıpsız taşır. Global decimal ayarı değiştirilmedi; başka sayısal alanlar (oran, miktar) etkilenmesin diye dönüştürücü yalnızca para alanlarında.

## D-031 · Ürün görselleri anonim statik dosya olarak sunulur
**Tarih:** 2026-12-17
**Karar:**
- Görseller `Images:RootPath` klasöründen (varsayılan `src/KatalogSiparis.Api/storage/images/products`, `.gitignore`'da) `/images/products/{barkod}.jpg` adresiyle sunulur.
- Kimlik istenmez. Yalnızca `.jpg`, `.jpeg`, `.png` ve `.webp` sunulur; diğer dosyalar ve klasör dışına çıkan yollar 404 döner. Yanıt bir gün önbelleğe alınabilir.
- Statik dosya katmanı CORS'tan sonra çalışır.
- `imageUrl` mutlak adrestir. Varsayılan olarak isteğin adresinden üretilir; üretimde `Images:PublicBaseUrl` ile sabitlenmeli.
- Dosya yoksa adres yine üretilir; Flutter 404'te kategori renginde yer tutucu gösterir.
**Neden:** Tarayıcıdaki `<img>` ve Flutter'ın görsel önbelleği Bearer başlığı göndermez. Ürün görseli gizli bilgi değil, katalog sitesinde de herkese açık olacak. Flutter web (CanvasKit) görselleri fetch ile çektiği için CORS başlığı gerekir. Proxy arkasında host başlığı değiştirilebileceği için üretimde sabit adres kullanılmalı (Faz 10).
**Sonra:** Küçük boyutlu görsel (thumbnail) ve yükleme Faz 6'da SkiaSharp (MIT) ile. ImageSharp, ticari kullanımda ücretli lisans istediği için kullanılmayacak (§1 maliyet kuralı).

## D-032 · Fiyat sunucuda çözülür
**Tarih:** 2026-12-17
**Karar:**
- Katalog ve ürün detayı, fiyatı istenen müşteriye göre sunucuda çözülmüş olarak döner: `price` ve `priceSource` (`Special`, `CustomerList`, `DefaultList`, `Base`).
- Öncelik: müşteriye özel fiyat → müşterinin fiyat listesi → varsayılan liste → ürünün temel fiyatı. Bir liste yalnızca `ValidFrom ≤ şimdi < ValidTo` aralığındayken kullanılır.
- Kural tek yerde, `PricePriority.Pick`. SQL tarafında aynı sıra `COALESCE` ile kurulur; fiyat adayları ürün sorgusunun içinde ilişkili alt sorgularla gelir. Sayfa başına tek sorgu (N+1 yok, testli) ve fiyata göre sıralama aynı ifadeyle yapılır.
- Nesne bazlı yetki sorgudan önce uygulanır:
  - Bayi `customerId` gönderse de her zaman token'daki müşterisinin fiyatını görür. `basePrice` ona hiç gönderilmez.
  - Satış temsilcisi yalnızca kendisine atanmış müşteriyi isteyebilir. Atanmamış veya var olmayan müşteri için 403 döner; müşterinin var olup olmadığı sızmaz.
  - Admin ve Personel her müşteriyi isteyebilir. Olmayan müşteri için 404 döner.
- Flutter'daki istemci tarafı fiyat çözümü (`CustomerPricing`, `/customers/{id}/prices`) kaldırıldı.
**Neden:** CLAUDE.md §4: toplamları ve fiyatı her zaman sunucu belirler. İstemcide çözüm, bayiye başka müşterilerin fiyat listelerini indirmeyi gerektirirdi. Fiyata göre sıralama ve sayfalama da ancak sunucuda doğru yapılabilir.

## D-033 · Sepet ürün özetini tutar, fiyatları barkod listesiyle yenilenir
**Tarih:** 2026-12-17
**Karar:**
- Sepet satırı, eklendiği andaki ürün özetini (ad, KDV, koli içi, çözülmüş fiyat) ve koli sayısını tutar.
- Seçili müşteri değişince bütün satırların fiyatı tek istekte yenilenir: `GET /products?barcodes=a,b,c&customerId=…`. İstek başına en fazla 100 barkod gider; fazlası parçalara bölünür.
- Yenileme sürerken veya başarısız olursa sepet sipariş gönderimine kapalıdır ("Fiyatlar güncellenemedi", tekrar dene).
- Yanıtta olmayan ürün (pasif veya silinmiş) eski bilgisiyle sepette kalır; Faz 5'te sipariş sırasında sunucu reddeder.
**Neden:** Katalog sayfalı olduğu için ürünün o an yüklü listede olması beklenemez; eski "barkod → liste" birleştirmesi görünmeyen ürünleri sepetten sessizce düşürürdü. Barkod başına ayrı istek N+1 olurdu. Sepetteki tutar önizlemedir; sipariş toplamını Faz 5'te yine sunucu hesaplar.

## D-034 · Arama Latin1_General_100_CI_AI, sıralama Turkish_100_CI_AI
**Tarih:** 2026-12-17
**Karar:** `Products.Name` sütununun harmanlaması `Turkish_100_CI_AI` oldu (migration `ProductNameTurkishCollation`; EF, sütundaki indeksi aynı işlem içinde düşürüp yeniden kurar). Ada göre sıralama böylece Türkçe alfabeye uyar: Cilt, Çiçek, Ilık, Işık, İnci… Şampuan, Uzun, Ürün. Arama ise sorguda `EF.Functions.Collate(..., "Latin1_General_100_CI_AI")` ile ad ve marka adında `LIKE` olarak yapılır; `%`, `_` ve `[` kaçışlanır. Sayısal terim ayrıca barkod başıyla eşleşir. Harmanlama adları SQL Server'a özgü olduğu için arama `IProductSearch` arkasında, Infrastructure katmanında.
**Neden:** Planda arama için de `Turkish_100_CI_AI` düşünülmüştü. LocalDB'de denendi: bu harmanlama Ş, Ö, Ç, Ğ, Ü'yü ayrı harf saydığı için "sampuan" ile "Şampuan"ı, "ornek" ile "Örnek"i eşleştirmiyor. `Latin1_General_100_CI_AI` ise "sampuan" → "Şampuan", "ISIK" → "ışık", "IZMIR" → "İzmir" eşleşmelerinin hepsini yapıyor. Bu, Flutter'daki `normalizeForSearch` ile aynı davranış; kullanıcı telefonda Türkçe klavye olmadan da arayabiliyor. Baştaki `%` yüzünden indeks zaten kullanılamadığı için sorguda harmanlama değiştirmenin performans bedeli yok.


## D-035 · İskonto sipariş satırı bazında, yüzde olarak
**Tarih:** 2026-12-17
**Karar:**
- İskonto sipariş satırında yüzde olarak tutulur. `OrderItems.DiscountRate` (5,2) ve `LineDiscount` (18,2) eklendi (migration `OrderItemDiscount`). Veritabanında check constraint'ler var: oran 0–100, iskonto tutarı negatif değil.
- Satır tutarı tek yerde hesaplanır: `LineAmounts.Calculate(birim fiyat, adet, KDV, iskonto)`. Sıra: brüt = birim × adet → iskonto = brüt × oran → net = brüt − iskonto → KDV = net × KDV oranı. Her adım 2 haneye, `AwayFromZero` yuvarlanır (D-004). Sipariş toplamı satırların toplamıdır.
- Sipariş bazında iskonto yok. Kimin, en fazla yüzde kaç iskonto verebileceği Faz 5 başında sorulacak.
**Neden:** Kullanıcının kararı (2026-12-17). Toptan kozmetikte iskonto ürüne ve koliye göre değişir. Satır bazında yüzde, faturadaki satır iskontosuyla birebir örtüşür. Yuvarlamanın her adımda yapılması, satırların toplamı ile sipariş toplamının kuruşu kuruşuna aynı çıkmasını sağlar.

## D-036 · Müşteri erişim kapsamı tek yerde; varsayılan fiyat listesi tek
**Tarih:** 2026-12-17
**Karar:**
- Hangi kullanıcının hangi müşteriyi gördüğü `CustomerAccess` ile sorguda belirlenir: Admin ve Personel tümünü, Satış Temsilcisi yalnızca kendisine atananları, Bayi yalnızca kendi kaydını görür; başka rol hiçbirini göremez. Katalogdaki müşteri fiyatı isteği (D-032) de aynı kuralı kullanır.
- Görünmeyen müşteri için 404 döner (403 değil). Böylece müşterinin var olup olmadığı sızmaz.
- Müşteri, fiyat listesi ve özel fiyat yazma işlemleri yalnızca Admin'e açık. Fiyat listelerini Personel de okuyabilir. Özel fiyatlar yalnızca Admin'e açık; bayi kendi fiyatını katalogda görür.
- Her zaman tam bir varsayılan liste vardır. Veritabanında filtreli benzersiz indeks bulunur (`IsDefault = 1`). Bir liste varsayılan yapılınca eskisi aynı işlemde bırakılır (`ExecuteInTransactionAsync`, önce eskisi düşürülür, sonra kaydedilir). Varsayılan işaret doğrudan kaldırılamaz (400). Varsayılan liste veya aktif müşteriye atanmış liste silinemez (409, kaç müşteriye atandığı mesajda yazar).
- Kabul edilen risk: bağlantı hatasında EF'in yeniden deneme stratejisi işlemi baştan çalıştırır. İlk deneme veritabanına ulaşmışsa ikinci deneme eski RowVersion yüzünden 409 alabilir. Kullanıcı formu yeniler ve tekrar kaydeder; veri bozulmaz.
**Neden:** Nesne bazlı yetki her uçta elle yazılırsa bir uçta unutulur (OWASP API1). Tek kural, tek test seti demek. Tek varsayılan liste kuralı fiyat önceliğinin (D-032) belirsiz kalmaması için gerekli. Kural yalnızca uygulamada olsaydı eşzamanlı iki istek iki varsayılan liste bırakabilirdi; indeks bunu veritabanında da engeller.

## D-037 · Istanbul saati sabit UTC+3; geçerlilik ekranda gün bazında
**Tarih:** 2026-12-17
**Karar:**
- Europe/Istanbul için saat dilimi paketi kullanılmaz; `core/formatting/istanbul_time.dart` sabit UTC+3 ile hesaplar. Türkiye 2016'dan beri yaz saati uygulamıyor. Kural değişirse yalnızca bu dosya değişir.
- Fiyat listesinin geçerliliği ekranda "ilk geçerli gün" ve "son geçerli gün" olarak seçilir, iki uç dahil. Sunucuya `ValidFrom` = ilk günün Istanbul 00:00'ı, `ValidTo` = son günden sonraki günün Istanbul 00:00'ı (hariç) olarak UTC gider. Sunucudaki kural değişmez: `ValidFrom ≤ şimdi < ValidTo`.
- Ekranda yazılan tutar (`1.234,56`) `parseMoneyInput` ile kuruşa (`int`), API'ye `kurusToApi` ile metne (`"1234.56"`) çevrilir. Üç ondalık hane, bozuk binlik ayırıcı veya 14 ve üstü hane reddedilir; sessiz yuvarlama yapılmaz.
**Neden:** Kullanıcı "31 Ocak'a kadar" diye düşünür; dışlayıcı bitiş saatini ona göstermek hataya açıktır. Tek bir sabit için saat dilimi veritabanı indirmek (web'de yüzlerce KB) gereksiz. Para girişinde `double` kullanmamak D-030 ve CLAUDE.md §4 ile aynı gerekçeye dayanır.

## D-038 · Yönetim ekranları: ürün kimliği katalogda, fiyat değişince katalog yenilenir
**Tarih:** 2026-12-17
**Karar:**
- Katalogdaki ürün bilgisine (`ProductDto`) `Id` eklendi; değişiklik geriye uyumlu. Fiyat yönetimi uçları (`/price-lists/{id}/items/{productId}`, `/customers/{id}/prices/{productId}`) ürün kimliği istiyor. Yönetim ekranındaki ürün seçici, ayrı bir uç açmak yerine katalog aramasını (`GET /products?search=`) kullanır.
- Flutter'da fiyat listesi, liste kalemi veya özel fiyat değişince `PricingActions` ilgili listeleri yeniler: müşteri formundaki liste seçicisini, katalog listesini ve ürün detayını. Böylece yönetici değişikliği katalogda hemen görür.
- Sayfalı yönetim listelerinin durumu (`PagedState<T>`, `PagedController`) ortak. Fiyat diyaloğu ve ürün seçici, liste kalemleriyle özel fiyatlarda aynı.
- Bayinin kendi müşteri kaydı, ayrıntı ucu yerine müşteri listesinden (`GET /customers`, sunucu ona yalnızca kendini döndürür) okunur. Ayrıntı görüntüleme KVKK için denetim kaydına yazılır (D-024); her açılışta bayi için kayıt üretmek gereksiz olurdu.
**Neden:** Barkod iş anahtarıdır (CLAUDE.md §4), ama yönetim uçları veritabanı kimliğiyle çalışıyor; kimliği katalogda vermek en az değişiklikti. Fiyat sunucuda çözüldüğü için (D-032) istemci kendi önbelleğini bilinçli olarak tazelemek zorunda.

## D-039 · Sipariş durum makinesi ve geçiş yetkisi tek yerde
> **Kısmen değişti (2027-01-01):** Personel ve Satış Temsilcisi durumu yalnızca yönetici izniyle değiştirir (D-057).
> **Kısmen değişti (2026-12-23):** bayi, Gönderildi durumundaki kendi siparişini iptal edebilir; "bayi → 403" ön kontrolü kalktı (D-044).
**Tarih:** 2026-12-23
**Karar:**
- Geçiş kuralları Domain'de, `OrderWorkflow` içinde. Akış: Taslak → Gönderildi → Onaylandı → Hazırlanıyor → Sevk edildi → Teslim edildi. Teslim edilmeden önceki her aşamadan İptal'e geçilebilir. Teslim edildi ve İptal son durumdur. Aynı duruma "geçiş" de geçersizdir.
- Kim ne yapabilir: Admin ve Personel geçerli her geçişi yapar. Satış Temsilcisi yalnızca **kendi oluşturduğu** Taslak siparişi gönderir veya iptal eder. Bayi hiçbir durumu değiştiremez.
- Görünürlük müşteri kuralıyla aynı (D-036): Satış Temsilcisi atanmış müşterilerinin siparişlerini, Bayi kendi müşterisinin siparişlerini görür. Görünmeyen sipariş 404 alır.
- Hata sırası: görünmüyor → 404; bayi → 403; durum makinesi izin vermiyor → **409**; rol veya sahiplik izin vermiyor → 403.
- `POST /orders/{id}/status` güncel detayı döner. Detayda `allowedTransitions` vardır: sunucu, isteği yapan kullanıcının o an yapabileceği geçişleri hesaplar. Flutter düğmeleri buna göre çizer, kendisi rol kontrolü yapmaz.
- Her geçiş aynı kayıtta `OrderStatusHistory`'ye yazılır: önceki/yeni durum, kim, ne zaman (UTC), isteğe bağlı not (en fazla 500 karakter). Gönderildi'ye geçişte `SubmittedAt` dolar.
- Eşzamanlı iki geçişten ikincisini `RowVersion` reddeder (409). Çift tıklamada ikinci istek zaten geçersiz geçiş olur (409); Flutter da istek sürerken düğmeleri kilitler.
- Migration `OrderStatusConstraints`: durum sütunları metin olarak saklandığı için (D-020) veritabanında check constraint'ler eklendi. Bunlar `Orders.Status` ve `OrderStatusHistory.ToStatus/FromStatus` sütunlarında yalnızca bilinen değerleri kabul eder ve `FromStatus <> ToStatus` koşulunu arar. Geçmiş tablosu ilk migration'da zaten vardı.
- Sahte modda Flutter aynı kuralların Dart kopyasını (`order_workflow.dart`) kullanır. Bu kopya yalnızca sahte depoda çalışır.
**Neden:** Durum kuralı birden çok uçta (ileride toplu işlem, Excel, rapor) elle yazılırsa bir yerde bozulur. Tek saf sınıf birim testle bütün matris üzerinden kanıtlanabilir. 409 ile 403'ün ayrılması kullanıcıya doğru mesajı verir: "bu adım artık yapılamaz" ile "bu adımı siz yapamazsınız" farklı şeylerdir. Düğmeleri sunucunun belirlemesi, istemci ile sunucu kurallarının ayrışma riskini azaltır.

## D-040 · Sipariş oluşturma: doğrudan Gönderildi, Id'den numara, kullanıcıya bağlı idempotency
> **Kısmen değişti (2026-12-23):** bayi de sipariş verir, yalnızca kendi müşterisi adına ve iskontosuz (D-044).
**Tarih:** 2026-12-23
**Karar:**
- `POST /api/v1/orders` gövdesi yalnızca `customerId`, `note`, `idempotencyKey` ve `items[{barcode, quantity, discountRate}]` alanlarını okur. Fiyat ve toplam alanı yoktur. Gönderilse de yok sayılır. Birim fiyat `PriceResolver` ile çözülür (D-032), satır tutarları `LineAmounts` ile hesaplanır (D-035). Sipariş toplamı satırların toplamıdır.
- Sipariş Taslak olarak kaydedilir (geçmiş: boş → Taslak). Aynı işlemde (transaction) Gönderildi'ye geçirilir (geçmiş: Taslak → Gönderildi, `SubmittedAt` dolar). Sunucuda ayrı bir taslak/sepet aşaması yoktur; sepet istemcide tutulur (D-033).
- Numara `SP-{yıl}-{Id:D6}` biçimindedir. Önce geçici benzersiz numarayla (`TMP-` + 16 onaltılık hane) eklenir, Id alınınca aynı işlemde kalıcı numara yazılır. Ayrı sayaç tablosu ve yeni migration gerekmez. Yıl, gönderim anının UTC yılıdır.
- Idempotency: `idempotencyKey` zorunludur (8-64 karakter, harf/rakam/tire). Anahtar bu kullanıcının bir siparişine aitse yeni kayıt açılmaz, mevcut sipariş 200 ile döner. Gövde farklı olsa da sonuç değişmez. Anahtar başka kullanıcının siparişine (veya silinmiş bir siparişe) aitse 409 döner. Eşzamanlı ikinci istek benzersiz indekse (`IX_Orders_IdempotencyKey`) takılır. Bu durumda kayıt bırakılır, kazanan sipariş aynı kurala göre döner. İlk oluşturma 201 + `Location` ile döner.
- Kontrol sırası: Bayi veya rolsüz → 403 (D-028); gövde doğrulaması → 400; mevcut anahtar → 200/409; müşteri `CustomerAccess` ile görünmüyor → 404; pasif müşteri, bulunamayan veya satışta olmayan barkod (`items[i].barcode`), sınırı aşan iskonto (`items[i].discountRate`) → 400.
- Satış Temsilcisinin satır iskontosu sınırı `Orders:SalesRepMaxDiscountRate` ayarıdır, varsayılan **0**. Uygulama açılırken 0-100 aralığı denetlenir. Admin ve Personel için sınır yoktur (0-100).
- Kabul edilen risk: bağlantı hatasında yeniden deneme stratejisi işlemi baştan çalıştırırsa istek 500 ile bitebilir. Aynı anahtarla tekrar gönderim güvenlidir.
**Neden:** D-028'e göre siparişi yetkili personel girer; taslağı sunucuda bekletmek ikinci bir onay adımı yaratırdı. Numarayı Id'den üretmek, eşzamanlı isteklerde tekrar eden numara riskini sayaç kilidi olmadan ortadan kaldırır. Anahtarın kullanıcıya bağlanması, tahmin edilen bir anahtarla başkasının siparişinin okunmasını engeller (OWASP API1). İskonto sınırının varsayılanı 0'dır, çünkü kullanıcı henüz sınır vermedi; en güvenli başlangıç budur ve ayarla değiştirilebilir.

## D-041 · Ürün görseli yükleme: tür içerikten, ad barkoddan, sürüm dosya zamanından
**Tarih:** 2026-12-23
**Karar:**
- `PUT /api/v1/products/{barcode}/image` (multipart, tek alan `file`), yalnızca Admin. Yanıt `{"imageUrl": "..."}`. Pasif ürüne yüklenebilir; silinmiş ürün 404 alır.
- Dosya en fazla 2 MB (2.097.152 bayt). Tür ilk baytlardan belirlenir (JPEG, PNG, WebP). Uzantı ve Content-Type aynı türü göstermiyorsa 400 döner. İstek sınırı 3 MB'dir; aşılırsa da Türkçe mesajlı 400 (`errors.file`) döner, çünkü form model bağlamadan önce `ImageUploadForm` filtresinde okunur.
- İstemcinin dosya adı kullanılmaz ve loglanmaz. Ad, veritabanındaki barkod ile algılanan türün uzantısıdır (`.jpg`, `.png`, `.webp`). Barkod başına tek görsel kalır.
- Akış: içerik aynı klasöre `.tmp` olarak yazılır (sunulmaz). Tek işlemde `ImageFileName` ve AuditLogs kaydı yazılır, sonra dosya yerine taşınır. İşlem tamamlanınca diğer uzantılı eski dosyalar silinir. Hata olursa veritabanı geri alınır ve geçici dosya silinir.
- Dosya o an okunuyorsa taşıma ve silme kısa aralıklarla (toplam 750 ms) yeniden denenir. Eski dosya yine silinemezse istek başarılı sayılır, uyarı loglanır.
- Yayınlama süreç içi bir kilitle sıraya girer; böylece bir yüklemenin temizliği, araya giren başka yüklemenin dosyasını silmez. Birden çok sunucu örneği çalışırsa ortak depolama ve dağıtık kilit gerekir.
- Dosya diskte varsa `imageUrl` sonuna `?v={değişme zamanı}` eklenir; yoksa adres eskisi gibidir.
- Kabul edilen risk: dosya taşındıktan sonra veritabanı onayı (commit) kalıcı olarak başarısız olursa yeni dosya klasörde kalır. Tür aynıysa eski görselin yerini almış olur; tekrar yükleme durumu düzeltir.
**Neden:** Uzantı ve Content-Type istemcinin beyanıdır, tek başına güvenilmez. Dosya adını sunucunun üretmesi klasör dışına yazmayı ve kişisel bilgi içeren adların sızmasını önler. Görseller bir gün önbellekte kaldığı için (D-031) aynı adlı yeni görsel ancak farklı adresle hemen görünür. Görsel küçültme bu karara dahil değil; ücretsiz lisanslı bir kütüphane ayrıca seçilecek.

## D-042 · Sipariş özeti raporu: Istanbul günü, iptal hariç, gruplama bellekte
**Tarih:** 2026-12-23
**Karar:**
- `GET /api/v1/reports/order-summary?from&to` (iki uç dahil, Istanbul takvim günü, en fazla 366 gün). Yalnızca Admin ve Personel erişebilir. Sorgu yine de `OrderAccess` ile daraltılır.
- Gün, siparişin `CreatedAt` değerinin Europe/Istanbul karşılığıdır. Siparişler doğrudan Gönderildi durumunda oluştuğu için bu, gönderim günüyle aynıdır (D-040). Yalnızca İptal hariç tutulur.
- Aralık sınırları `TimeZoneInfo("Europe/Istanbul")` ile UTC'ye çevrilir. Veritabanından yalnızca `CreatedAt` ve `GrandTotal` okunur, gruplama bellekte yapılır.
- Yanıtta yalnızca siparişi olan günler bulunur. Tutarlar metin olarak döner (D-030).
- Arayüzde Personel Yönetim sekmesini görür, ama yalnızca `adminOnly: false` olan bölümleri (raporları) açabilir.
**Neden:** Saat dilimi kuralı SQL'e taşınmayınca tek yerde kalır ve birim testiyle kanıtlanır. Aralık sınırlı olduğundan bellekte gruplamanın maliyeti düşüktür. Rapor yeni bir sekme açmak yerine Yönetim'in altında durur; böylece ileride eklenecek raporlar (Faz 9) aynı yere girer.

## D-043 · Geliştirme veritabanı bilgisayardaki SQL Server'da, testler LocalDB'de
**Tarih:** 2026-12-23 · Testlerin yeri D-062 ile değişti.
**Karar:**
- Geliştirme veritabanı `KatalogSiparis`, bilgisayardaki SQL Server 2025 Developer sunucusunda (`SUAYB`) durur ve SSMS 22 ile yönetilir. Bağlantı Windows kimlik doğrulamasıyla, şifreli (`Encrypt=True`, `TrustServerCertificate=True`) kurulur. Bağlantı dizesi `appsettings.json` içindedir; içinde şifre yoktur.
- Entegrasyon testleri LocalDB'deki `KatalogSiparis_Test` veritabanında kalır (`KATALOG_TEST_CONNECTION` ile değiştirilebilir).
- Başka bir bilgisayarda bağlantı dizesi `dotnet user-secrets` ile ezilir.
- Eski LocalDB `KatalogSiparis` veritabanı silinmedi. İçinde yalnızca seed ve deneme verisi vardı, taşınmadı.
**Neden:** Kullanıcı veritabanını SSMS'te kendi sunucusunda görmek ve yönetmek istedi. Testler her çalışmada test veritabanını silip yeniden kurduğu için asıl sunucudan ayrı tutuldu. Developer Edition geliştirme için ücretsizdir; canlı ortamda kullanılamaz, canlı ortam Faz 10'da ayrıca seçilecek.

## D-044 · Bayi sepetle kendi adına sipariş verir; satış adet bazında
**Tarih:** 2026-12-23
**Karar:** (Kullanıcı kararı; D-028'in yerine geçer.)
- Bayi katalogdan sepete ürün ekler ve **yalnızca kendi müşteri kaydı adına** sipariş verir. Müşteri seçemez, müşterisi sunucuda kullanıcısından alınır. Başka bir müşteri adına istek 403 alır.
- Sepette miktar **adet** olarak girilir. Koli zorunluluğu yoktur; koli içi adet yalnızca bilgi olarak gösterilir. Sunucu zaten adet tutuyor; değişiklik Flutter sepetinde.
- Bayi siparişlerinin durumunu ve geçmişini izler. Tek müdahalesi: kendi siparişini **Gönderildi** durumundayken (firma onaylamadan) **iptal** edebilir. Onaylandıktan sonra iptal edemez; başka hiçbir geçişi yapamaz. Bu, D-039'daki "bayi hiçbir durumu değiştiremez" kuralını bu tek geçiş için genişletir.
- "Kendi siparişi", bayinin müşteri kaydına ait her sipariştir. Firmanın onun adına girdiği siparişi ve aynı firmanın başka bayi kullanıcısının siparişini de iptal edebilir (kullanıcı kararı).
- Gövdede `customerId` boş olabilir. Başka bir müşteri verilirse, müşteri var olsun olmasın aynı 403 döner; müşterinin varlığı sızmaz.
- Bayi iskonto giremez: 0'dan büyük oran 400 alır. Aksi halde bayi API'yi doğrudan çağırıp kendine iskonto yazabilirdi.
- Durum değiştirmede hata sırası artık bütün rollerde aynı: görünmüyor → 404, geçersiz geçiş → 409, yetkisiz → 403. Onaylanmış siparişi iptal etmek isteyen bayiye 403 ile nedeni söylenir. Flutter hatadan sonra siparişi yeniler, böylece eski düğme ekranda kalmaz.
- Sepette bir satır en fazla 99.999 adettir (sunucu sınırı 100.000). "Sepete ekle" 1 adet ekler.
- Bayinin müşteri kaydı yüklenemezse sipariş gönderilemez; sepet "Tekrar dene" gösterir.
- Personel tüm siparişleri, Satış Temsilcisi atanmış müşterilerinin siparişlerini izler. Bu ikisinin durum müdahalesinin **yönetici iznine** bağlanması kullanıcı isteğiyle en sona, Faz 11'e alındı. İznin biçimi o fazda kararlaştırılacak. O zamana kadar D-039'daki kural geçerli.
**Neden:** Kullanıcı kararı: bayiler siparişlerini kendileri verecek ve vazgeçtiklerinde iptal edebilecek, satış koli yerine adet bazında yapılıyor. İptalin onaydan önceyle sınırlanması, hazırlanmaya başlamış bir siparişin bayi tarafından bozulmasını önler. Durum değişikliği sevkiyatı ve faturayı etkilediği için Admin dışındaki rollerin müdahalesi kontrol altında tutuluyor.

## D-045 · Sipariş özetinde durum dağılımı; iptal ayrı satırda, toplam dışında
**Tarih:** 2026-12-23
**Karar:** (Kullanıcı isteği; D-042'yi genişletir.)
- `GET /reports/order-summary` yanıtına `byStatus` eklendi: seçilen aralıkta her durumun sipariş sayısı ve KDV dahil tutarı, akış sırasıyla. İptal edilenler de burada görünür.
- Günlük tablo ve genel toplam eskisi gibi iptalleri içermez. Ekranda Gönderildi durumu "Onay bekleyen (Gönderildi)", iptal satırı "İptal (toplama girmez)" olarak yazılır.
- Durum, siparişin şu anki durumudur; gün, siparişin oluşturulduğu gündür. Bugün iptal edilen eski bir sipariş, verildiği günün aralığında görünür.
- Siparişler ve Yönetim sekmesine dokununca açık liste ve rapor yeniden yüklenir; iki ekranda da "Yenile" düğmesi vardır.
**Neden:** İptaller toplamdan sessizce düşünce kullanıcı siparişin nereye gittiğini göremiyordu. Ayrı satır, ciroyu bozmadan iptalleri ve onay bekleyen işi gösterir. Sekmeler durumunu koruduğu için ekranlar eski veriyle açık kalıyordu.

## D-046 · Ürün, marka, kategori ve kullanıcı yönetimi: kurallar tek serviste, silme kuralı kayda göre
**Tarih:** 2026-12-24
**Karar:**
- Ürün ekleme, güncelleme ve geri getirme kuralları tek serviste; yönetim ekranı ile Excel aktarımı aynı servisi kullanır. Barkod sonradan değişmez (ürünün kimliği ve görsel dosyasının adıdır).
- Ürün soft delete edilir. Marka ve kategori kalıcı silinir, ama ürünü (silinmişler dahil) veya alt kategorisi varsa 409. Kullanıcı silinmez, pasif yapılır.
- Marka ve kategori adı büyük/küçük harf ve I/İ/ı/i farkı sayılmadan benzersizdir. Üst kategoriler için ayrı filtreli benzersiz indeks var (`CategoryRootNameUnique`). Kategori kendi altına taşınamaz; adında `>` olamaz (Excel'de "Üst > Alt" ayracı).
- Güncellemeler `rowVersion` ister. Görsel yükleme ve şifre sıfırlama sürümü değiştirir; form yeni sürümü alır, kaydedilmemiş değişiklikler korunur.
- `UserDto` bayinin müşteri unvanını taşır: ekran yalnızca adı göstermek için kişisel veri içeren müşteri ayrıntısını açmaz (KVKK).

**Neden:** İki giriş yolu (form ve Excel) ayrı kural taşırsa zamanla ayrışır. Silinmiş ürün geri getirilebildiği için markası ve kategorisi durmalıdır.
**Bilinen sınırlar:** Ürün silme `rowVersion` istemez. Sunucu ondalık KDV kabul eder, istemci tam sayı kullanır; ondalıklı oran formdan kaydedilirse yuvarlanır. Üst kategori tam ekleme anında silinirse yanıt 500 olur. İki yönetici aynı anda ters yönde taşırsa kategori döngüsü oluşabilir; ağaç okuması buna dayanıklıdır.

## D-047 · Excel aktarımı: satır satır, istek içinde, düzeltilip yeniden yüklenebilen rapor
**Tarih:** 2026-12-24
**Karar:** (Kullanıcı kararları: hazır liste yok, uygulama şablon verir; fiyatlar KDV hariç; kayıtlı barkod güncellenir; bilinmeyen marka/kategori satır hatasıdır.)
- Yalnızca `.xlsx`, en fazla 5 MB ve 5.000 satır. Sütunlar başlık adıyla bulunur; eksik başlıkta dosyanın tamamı reddedilir.
- Her satır ayrı kaydedilir, hatalı satır diğerlerini durdurmaz. Hata raporu, hatalı satırların özgün değerleri + "Hata" sütunudur; düzeltilip aynen yüklenebilir.
- Belirsiz değer tahmin edilmez: metin olarak `1.234` hatadır. Formül çalıştırılmaz, Excel'in kayıtlı sonucu okunur. Silinmiş ürün geri gelir ve aktif olur; mevcut üründe aktiflik ve görsel korunur.
- Aktarım istek içinde çalışır, aynı anda tek aktarım olur (ikincisi 409). İstemci yanıtı 15 dakika bekler. Bağlantı koparsa sonuç belirsiz sayılır ve kullanıcı geçmişe yönlendirilir. Yarıda kesilirse satır arasında durur, durum "Yarıda kesildi" olur.
- Güvenlik: içerik türü ve zip imzası denetlenir, açılmış boyut okurken sayılır (50 MB, zip bombası), dosya diske yazılmaz, adı loglanmaz, rapor hücreleri formüle dönüşmez.
- Paketler: ClosedXML (MIT), SixLabors.Fonts 1.0.0'a sabitlendi (Apache 2.0; sonraki sürümlerin lisansı farklı), `file_picker` (MIT).

**Neden:** Arka plan kuyruğu bu ölçekte gereksiz karmaşıklık olurdu: 5.000 yeni satır geliştirme bilgisayarında 16 sn sürdü, değişikliksiz tekrar 5 sn.
**Bilinen sınırlar:** Tek aktarım kilidi süreç içindedir; API birden çok sunucuda çalışırsa veritabanı kilidi gerekir.

## D-048 · Küçük görsel yüklemede üretilir, eskileri için büyük görsel kullanılır
**Tarih:** 2026-12-24
**Karar:**
- Yüklemede en uzun kenarı 320 px'i geçmeyen WebP kopya SkiaSharp (MIT) ile üretilir; EXIF yönü uygulanır, görsel büyütülmez, 40 megapikselden büyüğü çözülmez.
- Kopya üretilemezse yükleme yine başarılıdır. `thumbnailUrl` null ise istemci büyük görseli gösterir; ayrıntı ekranı hep büyüğünü kullanır.
- Aynı biçimde art arda yüklemede sürüm (`?v`) değişmeyebiliyordu: dosya zamanı aynı saat adımına denk geliyordu. Yeni dosyanın zamanı artık eskisinden kesin büyüktür.

**Neden:** Katalog ızgarası her kart için 2 MB'a varan dosya indirmesin. ImageSharp'ın ticari lisans şartı nedeniyle SkiaSharp seçildi.
**Bilinen sınırlar:** Önceden yüklenmiş görsellerin küçük kopyası yok; görsel yeniden yüklenince oluşur.

## D-049 · Barkod okuma: açık kaynak motor, onaylı ekleme, web'de elle giriş
**Tarih:** 2026-12-26
**Karar:** (Kullanıcı kararları: motor açık kaynak; okuma önce ürün kartını açar; web'de yalnızca elle giriş, mobilde kamera ve elle giriş; ekran tüm rollere açık.)
- Kamerada `flutter_zxing` 4.2 (MIT; motoru zxing-cpp, Apache 2.0). Planlanan `mobile_scanner` Android'de Google ML Kit kullandığı için seçilmedi. Paket yalnızca `barcode_camera.dart` içinde geçer; motor değişirse tek dosya değişir.
- Okuma cihazda ve internetsiz yapılır; görüntü saklanmaz, sunucuya gitmez.
- Okunan ürün sepete kendiliğinden girmez: kart açılır, adet seçilir, "Sepete ekle"ye basılır. Kart açıkken yeni okuma alınmaz. Aynı barkod kameradan 2 sn çıkmadan yeniden okunmaz.
- Okunan biçimler: EAN-13, EAN-8, UPC-A, Code 128, ITF. 12 haneli UPC-A ile başında 0 olan 13 haneli yazım birlikte aranır, birebir eşleşen önceliklidir.
- Ürün mevcut `GET /products?barcodes=` ucuyla bulunur; fiyatı ve yetkiyi yine sunucu çözer. Backend değişmedi.
- İzin reddedilirse açıklama, "Ayarları aç" ve "Tekrar dene" görünür; elle giriş her durumda çalışır. Ayar sayfası küçük bir `MethodChannel` ile açılır, ek paket yok.
- `camera` paketinin manifest'e eklediği mikrofon ve depolama izinleri kaldırıldı; `android.hardware.camera` zorunlu değil, kamerasız cihaza da kurulur. CI, derlenen APK'nın izinlerini denetler.

**Neden:** Otomatik ekleme daha hızlıdır ama yanlış okunan ürün fark edilmeden siparişe girer.
**Bilinen sınırlar:** Paketin geliştiricisine göre hasarlı ve uzaktaki barkodu ML tabanlı okuyucular daha iyi okur. Motor C++ kaynağından derlenir: `flutter test` için bilgisayarda C++ derleyicisi gerekir (Windows'ta Visual Studio "Desktop development with C++").

## D-050 · Çevrimdışı katalog: önce sunucu, bağlantı yoksa cihazdaki kopya
**Tarih:** 2026-12-26
**Karar:** (Kullanıcı kararları: yalnızca Android; temsilcide atanmış tüm müşterilerin fiyatları, Admin ve Personel'de yalnızca genel fiyatlar.)
- Cihazdaki veritabanı `drift` (MIT, SQLite). Web'de ve örnek veri modunda açılmaz; uygulama orada eskisi gibi çalışır. `drift_flutter` kullanılmadı, çünkü bakımı biten SQLite paketlerini de getiriyor.
- Ekranlar aynı depo arayüzünü kullanır. Sarmalayıcı önce sunucuya sorar, **yalnızca bağlantı hatasında** cihazdaki kopyayı okur. 401, 403 ve 404 yerel veriye düşmez: sunucunun reddettiği bilgi cihazdan gösterilmez.
- Bağlantı durumu cihazın Wi-Fi simgesinden değil, gerçek isteklerin sonucundan anlaşılır. Kopunca 3 saniye sonra, ardından 30 saniyede bir `GET /auth/me` ile yoklanır. Ek paket yok.
- Temsilcinin müşteri fiyatları `GET /api/v1/offline/customer-prices` ucundan iner (yalnızca Satış Temsilcisi, sayfa en fazla 20 müşteri). Yalnızca genel fiyattan ayrılan satırlar gelir ve öncelik sunucuda çözülmüştür (D-032). Telefon "satır varsa o, yoksa genel fiyat" der. Bu sonucun katalogla aynı olduğu, her müşteri ve ürün için entegrasyon testiyle kanıtlanır.
- Fiyatı inmemiş müşteri seçiliyse genel fiyat gösterilmez, bunun yerine açıklama çıkar.
- İndirme bellekte toplanır ve tek işlemde yazılır; yarıda kesilirse eski veri kalır. Girişte, bağlantı veya uygulama geri gelince (1 saatten eskiyse) ve menüden elle yenilenir.
- Veri kullanıcıya bağlıdır; çıkışta ve oturum düşünce silinir. Müşteriden yalnızca kod, unvan ve şehir saklanır.
- Android yedeklemesi kapatıldı (`allowBackup`, `dataExtractionRules`).

**Neden:** Sunucu önce geldiği için internet varken fiyat her zaman günceldir ve çevrimiçi davranış değişmez. Önceliği telefonda çözmek aynı kuralın iki yerde yaşaması demekti.
**Bilinen sınırlar:** Veritabanı ayrıca şifrelenmez; uygulamanın özel klasörüne ve cihazın kendi şifrelemesine güvenilir. Kaybolan telefondaki veri uzaktan silinemez. Görsellerden yalnızca daha önce açılmış olanlar görünür.

## D-051 · Sipariş kuyruğu: aynı anahtar, onaylanan toplam
**Tarih:** 2026-12-26
**Karar:** (Kullanıcı kararları: otomatik gönderim, fiyat değiştiyse sor; çıkışta uyar ve siparişi sakla.)
- Bağlantı yoksa Temsilci ve Bayinin siparişi cihazda saklanır, sepet boşalır. Admin ve Personel eskisi gibi hata görür, sepetleri kalır.
- Kuyruktaki sipariş her denemede **ilk idempotency anahtarını** kullanır (D-040). İlk istek sunucuya ulaşmış ama yanıtı kaybolmuşsa ikinci sipariş açılmaz.
- `POST /orders` isteğe bağlı `expectedGrandTotal` alır: kullanıcının gördüğü toplam. Yalnızca karşılaştırılır, siparişe yazılmaz. Sunucunun toplamı farklıysa sipariş açılmaz; 409, `code: "price-changed"` ve `currentGrandTotal` döner. Kullanıcı yeni toplamı onaylarsa sipariş onunla gönderilir.
- Karşılaştırma anahtar aramasından sonra yapılır: zaten açılmış sipariş, fiyat değişse de 200 ile döner.
- Diğer 4xx yanıtları siparişi "Gönderilemedi" yapar; kullanıcı sepete alır veya siler. Bağlantı hatası, 401, 429 ve 5xx'te sipariş bekler.
- Sunucuya ulaşmış olabilecek sipariş kesin yanıt gelene kadar silinemez.
- Sipariş yalnızca onu giren kullanıcının oturumunda görünür ve gönderilir. Gönderim uygulama açıkken yapılır.

**Neden:** Fiyatı göndermeden önce ayrı bir istekle sormak, iki istek arasında fiyatın değişmesine açık kalırdı. Karşılaştırmayı sunucu sipariş açarken yapınca bu boşluk yok. "Toplamı her zaman sunucu hesaplar" kuralı bozulmaz: gönderilen toplam bir siparişi yalnızca durdurabilir.
**Bilinen sınırlar:** Uygulama kapalıyken gönderim yapılmaz. Gönderilmemiş sepet uygulama kapanınca kaybolur; kuyruktaki sipariş kaybolmaz.

## D-052 · Satış raporları: iptal hariç her sipariş, tek sorguda liste ve toplam, grafikler paketsiz
**Tarih:** 2026-12-29
**Karar:** (Kullanıcı kararları: raporları Admin ve Personel görür; satış iptal dışındaki her sipariştir; en çok satanlar önce tutara göre sıralanır; Excel indirme şimdilik yok.)
- `GET /reports/customer-sales` ve `GET /reports/top-products` eklendi; `order-summary` yanıtına aylık toplamlar (`months`) geldi. Aralık kuralları D-042 ile aynı. `limit` en fazla 100, `sort` yalnızca `amount` veya `quantity`.
- Müşteri ve ürün gruplaması SQL'de yapılır, müşteri veya ürün başına tek satır döner. Sıralama ve toplam bu satırlardan hesaplanır; liste ile toplam aynı sorgudan geldiği için birbirini tutar. Listeye girmeyenler ekranda "Diğer" satırında toplanır.
- Silinmiş müşteri ve ürünün satışı raporda kalır. Gruplama kimlikle yapılır, adlar sorgu filtresi kapatılarak ayrıca okunur. Müşteriden yalnızca kod ve unvan döner (KVKK).
- Müşteri satışları KDV dahil tutara göre sıralanır, KDV hariç tutar da yazar. Ürün tutarı KDV hariç ve iskonto düşülmüştür (`LineTotalExVat`).
- Grafikler `features/reports/presentation/widgets` altındaki iki küçük widget'tır; grafik paketi eklenmedi. Siparişsiz gün ve aylar 0 olarak görünür. Aynı değerler grafiğin altındaki tabloda da vardır.

**Neden:** Raporlar aynı satış tanımını kullanınca toplamları birbirini tutar; bu, entegrasyon testiyle kanıtlanır. Silinen müşteriyi rapordan düşürmek geçmiş ciroyu değiştirirdi. İki basit çubuk türü için paket eklemek, `material_ui` kullanan uygulamada gereksiz uyum riskiydi.
**Bilinen sınırlar:** 100'den sonraki müşteri ve ürünler tek tek listelenmez. Ürün adı güncel addır, siparişteki kopya ad farklı olabilir. Raporlar çevrimdışı çalışmaz.

## D-053 · Silinmiş müşteri ayrı bir işlemle anonimleştirilir
**Tarih:** 2026-12-29
**Karar:** Silme (soft delete) aynı kalır. Admin, silinmiş müşteriyi ayrıca ve geri alınamaz biçimde anonimleştirir: unvan "Anonim müşteri #id", kod `ANON-{id}` olur, diğer kişisel alanlar boşalır. Bağlı bayi kullanıcısı ve eski denetim kayıtlarındaki değerler de temizlenir.
**Neden:** Kişisel veri silinebilmeli, ama sipariş ve ciro geçmişi bozulmamalı. Silmeyi doğrudan anonimleştirme yapmak, yanlış silinen müşteriyi geri getirmeyi (D-024) imkânsız kılardı.
**Bilinen sınırlar:** Sipariş notundaki serbest metin ve eski yedekler kapsam dışıdır.

## D-054 · Web'de yenileme anahtarı HttpOnly çerezde
**Tarih:** 2026-12-29 · **D-026'yı web için değiştirir**; Android aynı kalır.
**Karar:** Web istemcisi `X-Session-Mode: cookie` gönderir; yenileme anahtarı yalnızca `HttpOnly`, `Secure`, `SameSite=Strict` çerezde durur, erişim anahtarı bellektedir. Çerezli istekte özel başlık ve izinli `Origin` zorunludur (CSRF). Web, API ile aynı adresten sunulur (`Web:RootPath`).
**Neden:** Tarayıcı deposundaki anahtarı sayfaya sızan herhangi bir script okuyabilir; HttpOnly çerezi okuyamaz.
**Sonuç:** Web ayrı bir alan adında barındırılırsa oturum korunmaz. Sayfa yenilenince oturum sunucudan alınır; sunucuya ulaşılamazsa "Tekrar dene" görünür.

## D-055 · Excel indirme: sunucuda, ekranla aynı kurallar, eksik dosya yok
**Tarih:** 2026-12-29 · D-052'deki "Excel indirme şimdilik yok" notunun yerine geçer.
**Karar:** Dosyaları sunucu üretir (`/api/v1/exports`). Siparişler `OrderAccess.Scope`, raporlar `ReportService` ile üretilir. Ürün ve fiyat dosyaları içe aktarma şablonunun sütunlarını taşır; düzeltilip geri yüklenebilir. Tutar ve adet sayı hücresidir; barkod, kod, vergi no ve telefon metindir. 20.000 satırı aşan istek 409 alır. Müşteri dosyasını yalnızca Admin indirir, her indirme denetim kaydına yazılır.
**Neden:** İstemcide üretmek yetki ve toplam kurallarını ikinci kez yazmak olurdu. Sessizce kesilen dosya yanlış toplam demektir; hata vermek daha güvenlidir.

## D-056 · Dağıtım: elden kurulan imzalı APK, kendi sunucusunda ücretsiz araçlar
**Tarih:** 2026-12-29 · İmza anahtarının yeri ve güncelleme yolu D-059 ile değişti.
**Karar:** (Kullanıcı kararı) Google Play yok; imzalı APK cihazlara elden kurulur. Uygulama kimliği `com.suaybhizar.katalogsiparis`. İmza anahtarı repoda ve CI'da yoktur; anahtar yoksa paket imzasız kalır, debug anahtarına düşmez. Barındırma için karşılaştırma ve adımlar [DEPLOYMENT.md](DEPLOYMENT.md) içindedir; canlı kurulum yapılmadı.
**Neden:** Kullanıcı sayısı az ve bilinen kişiler. Yanlış anahtarla dağıtılan uygulama sonradan güncellenemez.

## D-057 · Sipariş durumu değişikliği kalıcı yönetici izniyle
**Tarih:** 2027-01-01
**Karar:** (Kullanıcı kararı; D-039 ve D-044'ü değiştirir.)
- Admin, Personel veya Satış Temsilcisine kullanıcı ekranından kalıcı izin verir ve geri alır. Tek izin ilerletme ve iptali kapsar. Değişiklik başına onay yok. İzin, siparişin görünürlüğünü (`OrderAccess`) genişletmez: Temsilci yine yalnızca atanmış müşterilerinin siparişlerine dokunur.
- İzinsiz Personel ve Temsilci yalnızca kendi girdiği siparişte, onaydan önce işlem yapar (Taslak'ı gönderir veya iptal eder, Gönderildi'yi iptal eder). Admin ve Bayi kuralları aynı kalır.
- İzin `Users.OrderStatusGrantedByUserId` ve `OrderStatusGrantedAt` sütunlarındadır; ayrı bir bayrak yoktur. Veritabanı kısıtı izni Staff ve SalesRep dışında kabul etmez.
- İzin her istekte veritabanından okunur, JWT'ye konmaz. Geri alınan izin aynı token'la bile hemen biter.
- `OrderStatusHistory.AuthorizedByUserId`, izni veren Admin'in o anki kopyasıdır ve yalnızca geçiş izin sayesinde yapıldıysa dolar. İzni verenin adı bayiye gönderilmez.
- Rol değişince izin düşer. `canChangeOrderStatus` gönderilmezse izin olduğu gibi kalır; eski istemci izni sessizce silmez. İzin değişikliği `AuditLogs`'a yazılır.
- Geçişte bütün kullanıcılar izinsiz başlar.
**Neden:** Her değişiklikte onay, Admin ulaşılamadığında sevkiyatı durdururdu. İzni verenin ayrı sütunda tutulması "izin var ama kim verdi belli değil" durumunu imkânsız kılar. Token'a konan izin geri alındıktan sonra 15 dakika daha geçerli kalırdı.
**Bilinen sınır:** İzni veren Admin sonradan pasife alınırsa izin sürer; ayrıca kapatılmalıdır.

## D-058 · Varsayılan gerçek API; örnek veri açıkça istenir ve ekranda yazar
**Tarih:** 2027-01-01 · D-012'deki varsayılanı değiştirir.
**Karar:** `USE_FAKE_API` varsayılanı bütün derlemelerde `false`. Örnek veri `--dart-define=USE_FAKE_API=true` ile açılır ve ekranın köşesinde "ÖRNEK VERİ" etiketi görünür. Sahte depolar kaldırılmadı. Testler onları varsayılana güvenmeden `test/helpers/fake_api.dart` ile açıkça ister.
**Neden:** `flutter run` sessizce örnek veriyle açılıyordu; girilen siparişin sunucuya gittiği sanılabilirdi. Sahte depolar testlerin çoğunu taşır ve sunucusuz demo sağlar.

## D-059 · Uygulama içi güncelleme, ayrı ve açık bir sürüm deposundan
**Tarih:** 2027-01-02 · D-056'yı değiştirir: ilk kurulum elden, sonrakiler uygulamadan.
**Karar:** (Kullanıcı kararı: güncelleme uygulamadan yapılır; kod deposu proje bitince gizli olacak.)
- `pubspec.yaml` sürümü artırılıp `main`'e gönderilince CI imzalı APK'yı ve `update.json`'u `katalog-siparis-surumler` deposunda yayınlar. Bu depoda kod yoktur ve herkese açıktır. Yalnızca belge veya yarım iş gönderilince sürüm çıkmaz.
- İmza anahtarı GitHub'da şifreli "secret" olarak durur ve yalnızca imzalama adımına verilir; derleme betikleri görmez. Sürüm deposunun belirteci yalnızca o depoya yazabilir.
- Uygulama indirilen paketi boyut ve SHA-256 ile, sonra paket adı, daha büyük build numarası ve **kurulu uygulamayla aynı imza** ile denetler. İndirme adresi kodda sabittir. Son onayı Android kullanıcıya sorar.
- Web sürümü sunucudaki `version.json` ile karşılaştırılır; yeniyse sayfa yenilenir.
**Neden:** Gizli depodan indirmek, uygulamaya GitHub belirteci gömmeyi gerektirirdi; APK'yı açan herkes onu okurdu. Asıl güvence imzadır: sürüm deposu ele geçirilse bile başka anahtarla imzalanmış paket kurulmaz.
**Bilinen sınırlar:** GitHub hesabı ele geçirilirse yeni sürüm imzalatılabilir; hesapta iki adımlı doğrulama açık olmalıdır. Sunucuyu güncellemez; sunucu uygulamadan önce güncellenir. Sessiz kurulum yoktur.

## D-060 · Erişim belirteci oturuma bağlı, oturum en fazla 30 gün
**Tarih:** 2027-01-02
**Karar:** Yenileme anahtarları ortak bir `SessionId` taşır, erişim belirtecinde `sid` bulunur. Her istekte tek sorguyla oturumun açık, kullanıcının aktif, rol ve müşterinin aynı olduğuna bakılır. Oturum, yenilense de girişten 30 gün sonra biter.
**Neden:** Pasife alınan veya şifresi sıfırlanan kullanıcının belirteci 15 dakika daha geçerli kalıyordu. Çalınan bir telefonda oturum sonsuza kadar sürebiliyordu. Bedeli istek başına bir indeksli sorgudur.

## D-061 · Şifre: uzunluk ve yaygın şifre denetimi; kendi şifresini değiştirme
**Tarih:** 2027-01-02
**Karar:** En az 10 karakter. Harf ve rakam zorunluluğu kalktı; en yaygın 10.000 şifre (SecLists, MIT), ardışık diziler, firma kelimeleri ve e-posta adı reddedilir. Kullanıcı şifresini mevcut şifresiyle kendisi değiştirir, diğer oturumları kapanır. PBKDF2 tur sayısı 220.000'dir; eski hash'ler girişte kendiliğinden yenilenir.
**Neden:** ASVS 5.0 ve NIST SP 800-63B karışım zorunluluğu istemez: kullanıcıyı `Password123` gibi kalıplara iter. Liste uygulamanın içindedir; şifre hiçbir dış hizmete gönderilmez.

## D-062 · Testler de bilgisayardaki SQL Server'da; LocalDB kullanılmaz
**Tarih:** 2027-01-02 · D-043'ün testlerle ilgili kısmını değiştirir.
**Karar:** (Kullanıcı kararı) Entegrasyon testleri `SUAYB` sunucusundaki `KatalogSiparis_Test` veritabanında çalışır. Testler onu her çalışmada silip kurar; adında `_Test` geçmeyen veritabanını silmeyi reddeder.
**Neden:** Tek veritabanı sunucusu kalır ve testler geliştirmedekiyle aynı sunucuda koşar. Testler artık asıl veritabanıyla aynı sunucuda olduğu için ad koruması eklendi.
