# İlerleme

Her oturumun sonunda güncellenir. Kurallar ve faz tanımları: [CLAUDE.md](../CLAUDE.md) §6.
Kararlar ve gerekçeleri: [DECISIONS.md](DECISIONS.md).

**Son güncelleme:** 2026-12-16 · **Şu anki faz:** 2 tamamlandı → sıradaki **Faz 3**

## Faz durumu

| Faz | İçerik | Durum |
|---|---|---|
| 0 | Hazırlık, durum raporu, belgeler | ✅ Tamamlandı (2026-12-16) |
| 1 | Backend iskeleti, DbContext, migration, seed, `/health` | ✅ Tamamlandı (2026-12-16) |
| 2 | Kimlik doğrulama, JWT + refresh token, roller | ✅ Tamamlandı (2026-12-16) |
| 3 | Katalog API'den (arama, filtre, sayfalama, görseller) | ⏳ Sıradaki · 🟡 Flutter tarafı fake veriyle hazır |
| 4 | Müşteriler ve fiyatlandırma | 🟡 Flutter tarafında fiyat önceliği var (`CustomerPricing.resolve`) |
| 5 | Sepet ve sipariş, idempotency, durum akışı | 🟡 Flutter sepet + sipariş gönderme fake veriyle hazır |
| 6 | Yönetim, Excel aktarımı, görsel yükleme | — |
| 7 | Barkod okuma | — |
| 8 | Çevrimdışı katalog | — |
| 9 | Raporlar | — |
| 10 | Sağlamlaştırma, güvenlik denetimi, release | — |

🟡 = istemci tarafında kısmen var, ama backend olmadığı için faz tamamlanmış sayılmaz.

## Faz 0'dan önce yapılanlar (2026-12-15)

Ayrıntı: [CALISMA_RAPORU_2026-12-15.md](CALISMA_RAPORU_2026-12-15.md)

- Flutter uygulaması: `catalog`, `customers`, `orders` özellikleri; her biri `domain / data / application / presentation`, Fake + Api repository.
- "Porselen ve erik" tasarım sistemi, gömülü fontlar, telefon/tablet/web yerleşimi.
- Türkçe para biçimi ve Türkçe arama, para kuruş cinsinden `int`.
- 46 test, GitHub Actions CI (analyze + test), `material_ui` geçişi.
- Git deposu ve GitHub'a ilk push.

## Faz 0 — Mevcut durum raporu (2026-12-16)

### Doğrulanan durum
| Kontrol | Sonuç |
|---|---|
| Flutter | 3.50.3 stable |
| `flutter analyze` | No issues found |
| `flutter test` | 46 test geçti |
| Git | `main`, uzak repo var, CI yeşil |
| Geçmişte gizli dosya (`.env`, `appsettings*`) | Yok |
| .NET | SDK 11.0.101; çalışma zamanları 10.0.16 ve 11.0.1 (.NET 8 yok) |
| SQL Server | LocalDB `MSSQLLocalDB` kurulu |
| `backend/` | Yok (Faz 1'de oluşturulacak) |

### CLAUDE.md ile farklar
| Konu | Şu an | Hedef (CLAUDE.md) | Ne zaman |
|---|---|---|---|
| .NET sürümü | 10/11 kurulu | 8 yazıyordu | **Karar:** .NET 10 LTS, CLAUDE.md güncellendi |
| `core/` klasörleri | `config/`, `formatting/`, `text/`, `widgets/` | `utils/`, `storage/` | **Karar:** mevcut adlar kalır, CLAUDE.md güncellendi |
| `api_client.dart` | Yalnızca Dio, interceptor yok | Token, hata, yeniden deneme | Faz 2 |
| `API_BASE_URL` varsayılanı | ✅ `https://localhost:7001/api/v1` | — | Faz 1'de yapıldı |
| API'den para | JSON sayı → `(num*100).round()` | String/decimal olarak al | Faz 3 (DTO string kabul etmeli) |
| Sipariş numarası | `S-00001` (fake) | `SP-2026-000123` | Faz 5 |
| Durum geçişleri | Yalnızca enum, kural yok | Geçiş kuralları sunucuda | Faz 5 |
| Giriş, roller, router koruması | Yok | 4 rol, go_router koruması | Faz 2 |
| Ekran başına widget testi | Katalog ve akış testleri var; müşteri seçimi, sipariş listesi ve detayı için ayrı test yok | Her ekrana en az bir | İlgili fazda |
| Android `applicationId` | `com.sirketadi.katalog_siparis` (yer tutucu) | Gerçek şirket kimliği | Faz 10 |

### Paket güncellemeleri (`flutter pub outdated`, güncelleme yapılmadı)
| Paket | Kullanılan | En son |
|---|---|---|
| flutter_riverpod | 2.6.1 | 3.5.0 (major; CLAUDE.md 2.x diyor) |
| go_router | 14.8.1 | 18.2.1 (major) |
| cached_network_image | 3.4.1 | 4.1.2 (major) |
| flutter_lints | 5.0.0 | 6.0.0 (major) |

Major güncellemeler kırıcı değişiklik içerebilir; ayrı bir adımda, kullanıcı onayıyla değerlendirilecek.

## Faz 1 — Backend iskeleti (2026-12-16)

### Bitti tanımı
| Madde | Sonuç |
|---|---|
| `dotnet build` | 0 uyarı, 0 hata (Debug ve Release; uyarılar hata sayılıyor) |
| `dotnet test` | 36 test geçti (24 birim + 12 entegrasyon) |
| Veritabanı oluşuyor | LocalDB `KatalogSiparis`: `InitialCreate` migration'ı + seed (3 marka, 5 kategori, 30 ürün, 2 fiyat listesi, 5 müşteri) |
| Swagger açılıyor | `https://localhost:7001/swagger` → 200; üretim ortamında 404 (testli) |
| `/health` | `Healthy` (veritabanı kontrolü dahil) |
| `flutter analyze` / `flutter test` | Temiz / 46 test |
| `dotnet list package --vulnerable` | Temiz |

### Yapılanlar
- `backend/`: Domain, Application, Infrastructure, Api + UnitTests, IntegrationTests; `net10.0`, merkezi paket yönetimi (D-021).
- Domain: CLAUDE.md §5'teki 14 tablo, ortak denetim alanları, `RowVersion` (ana tablolar), `ISoftDeletable` (ürün, müşteri, sipariş), EAN-13 doğrulama.
- EF Core: para `decimal(18,2)`, KDV `decimal(5,2)`, enum'lar metin (D-020), unique ve filtreli indeksler, check kısıtları, soft delete filtresi (D-022), UTC denetim alanları (`AuditableEntityInterceptor`, `TimeProvider`).
- Seed: yalnızca geliştirme/test, şifreler user-secrets'tan (D-019); her rolden bir kullanıcı.
- API: Serilog (konsol + `logs/`), correlation id, global hata yakalayıcı → ProblemDetails (stack trace yok), `UseStatusCodePages`, güvenlik başlıkları, CORS (geliştirmede yalnızca localhost), HSTS (üretim), Swagger yalnızca geliştirmede, `/api/v1` taban controller.
- CI: `backend` işi (SQL Server servis konteyneri, Release build, test, güvenlik açığı taraması).
- Lisans nedeniyle MediatR → Mediator, FluentAssertions → AwesomeAssertions (D-018).

### §8 güvenlik maddeleri (bu fazla ilgili olanlar)
- [x] Gizli değer repoda yok (bağlantı dizesi Windows kimlik doğrulaması; seed şifreleri user-secrets). CI'daki SQL şifresi yalnızca geçici test konteynerine ait.
- [x] Ham SQL yok (yalnızca check kısıtlarında sabit ifade).
- [x] Swagger sadece geliştirmede; üretimde hata detayı/stack trace dönmüyor (testli).
- [x] Güvenlik başlıkları (X-Content-Type-Options, X-Frame-Options, CSP, Referrer-Policy), HSTS.
- [x] CORS sadece izinli adresler (`Cors:AllowedOrigins`).
- [x] Loglarda şifre yok; correlation id başlığı log enjeksiyonuna karşı doğrulanıyor.
- [x] Şifreler ASP.NET Core `PasswordHasher` ile hash'leniyor (seed).
- [ ] Rate limiting, `[Authorize]`, token: Faz 2.

### Bilinen eksikler / notlar
- `Categories(ParentId, Name)` unique indeksi SQL Server'da yalnızca alt kategorileri kapsıyor (EF, nullable sütun için `ParentId IS NOT NULL` filtresi ekliyor). Üst kategori adlarının tekrarı Faz 6'daki doğrulamada engellenecek.
- Geliştirme sertifikası güvenilir değilse: `dotnet dev-certs https --trust` (bir kez, kullanıcı onayıyla).

## Faz 2 öncesi düzeltmeler (2026-12-16)

### Doğrulama
| Kontrol | Sonuç |
|---|---|
| `dotnet build` | 0 uyarı, 0 hata |
| `dotnet test` | 64 test geçti (42 birim + 22 entegrasyon); önceki 36 |
| `flutter analyze` / `flutter test` | Temiz / 46 test |
| Migration | Yeni migration yok; benzersiz indeksler olduğu gibi |

### Yapılanlar
1. **Seed yalnızca Development'ta:** `Database:MigrateAndSeedOnStartup` açıkken migration her ortamda çalışır, seed yalnızca `Development`'ta. Test: üretim ortamı, bayrak açık, seed şifreleri tanımlı → migration uygulanmış, tablolar boş (`SeedingTests`, ayrı veritabanı). Test, düzeltmeden önce kırmızıydı.
2. **Eksik seed kullanıcıları:** seeder katalog ve kullanıcılar olarak ikiye ayrıldı. Ürün verisi olsa da şifreler tanımlıysa eksik kullanıcılar eklenir, var olanlara dokunulmaz, tekrar açılışta çoğalmaz. Test: önce şifresiz açılış (30 ürün, 0 kullanıcı), sonra şifreli açılış (4 rol, bayi C001'e bağlı, temsilciye 3 müşteri atanmış). Test, düzeltmeden önce kırmızıydı.
3. **Silinmiş kaydı geri getirme, çakışmada 409 (D-024):**
   - `ProductRegistrationService` ve `CustomerRegistrationService` (Application). Faz 6 Excel aktarımı da bunları kullanacak.
   - `ProductInput` / `CustomerInput` + FluentValidation, Türkçe mesajlar.
   - Silinmiş kayıt aynı barkod/kodla eklenince geri gelir, yeni bilgilerle güncellenir, AuditLogs'a "Geri getirildi" yazılır.
   - Aktif kayıt varsa 409 ProblemDetails: "Bu barkodla kayıtlı bir ürün zaten var." / "Bu müşteri koduyla kayıtlı bir müşteri zaten var."
   - `AppDbContext`: SQL Server indeks hatası (2601/2627) → `UniqueConstraintException` → 409. `RowVersion` çakışması → 409.
   - `GlobalExceptionHandler`: `ValidationException` → 400 (alan bazında), çakışma → 409, gerisi 500 (değişmedi).
   - Testler yalnızca testte açılan `/__test/products` ve `/__test/customers` uçlarıyla gerçek API hattından geçer. Gerçek endpoint'ler `[Authorize(Admin)]` ile Faz 2'den sonra eklenecek.
   - Testler: ürün ve müşteri için geri getirme + 409, 5 paralel istekte tek kayıt, 400 doğrulama, olmayan marka, doğrulayıcı sınır testleri.

### Notlar
- Geri getirilen ürün/müşterinin eski liste fiyatları ve müşteriye özel fiyatları da geri gelir (kullanıcı kararı); sayıları denetim kaydında. Faz 4/6 yönetim ekranından düzeltilir.
- Müşteri denetim kaydına kişisel veri (VKN/TCKN, telefon, e-posta, adres) yazılmıyor.
- `IAppDbContext`'e `Entry<T>` eklendi: kaydetme başarısız olursa izlenen kayıt bırakılır, aynı DbContext'le devam edilebilir (Excel aktarımı için).

## Faz 2 — Kimlik doğrulama ve roller (2026-12-16)

### Bitti tanımı
| Madde | Sonuç |
|---|---|
| Rol bazlı yetki testleri geçiyor | ✅ `/users`: token yok → 401; Personel, Satış Temsilcisi, Bayi → 5 uçta 403; Admin → 200/201 |
| Token yenileme çalışıyor | ✅ Sunucu: rotasyon, tekrar kullanımda tüm oturumların kapanması, eşzamanlı yenilemede tek kazanan, 15 dk sonra access token reddi. Flutter: 401'de tek yenileme + tekrar deneme |
| `dotnet build` / `dotnet test` | 0 uyarı, 0 hata (Debug + Release) / 133 test (70 birim + 63 entegrasyon); önceki 64 |
| `flutter analyze` / `flutter test` | Temiz / 77 test; önceki 46 |
| `flutter build web` | Başarılı |
| `dotnet list package --vulnerable` | Temiz (`Microsoft.Bcl.Cryptography` 10.0.16'ya sabitlendi, D-025) |
| Gerçek API ile elle uçtan uca deneme | ✅ API düzeyinde yapıldı (2026-12-16), ayrıntı aşağıda "Faz 3 öncesi düzeltmeler" bölümünde |

### Yapılanlar
**Backend**
1. JWT altyapısı: `JwtTokenService`, `HttpCurrentUser` (denetim alanlarına `user:{id}`), `AdminOnly` / `StaffOrAdmin` / `CanPlaceOrders` politikaları, tüm controller'larda varsayılan `RequireAuthorization()`, giriş/yenileme rate limiting, Swagger Bearer, Türkçe 400/401/403/404/429 başlıkları. `Jwt:Key` yoksa veya kısaysa API açılmaz.
2. `/auth/login`, `/auth/refresh`, `/auth/logout`, `/auth/me` (`AuthService`): sebep söylemeyen hata, kullanıcı yokken de hash doğrulama, 5 hatada 15 dk kilit (atomik sayaç), refresh rotasyonu ve tekrar kullanım tespiti, AuditLogs (giriş, başarısız giriş, kilitlenme, token tekrar kullanımı).
3. `/users` (yalnızca Admin, `UserService`): sayfalı liste (en fazla 100), ekleme, güncelleme (`RowVersion` → 409), şifre sıfırlama. Bayi müşteriye bağlı olmalı, diğer roller bağlanamaz. Pasifleştirme/rol/müşteri değişikliği ve şifre sıfırlama oturumları kapatır. Admin kendini pasif yapamaz, rolünü değiştiremez. Enum'lar JSON'da metin.
4. Migration gerekmedi (Users ve RefreshTokens alanları yeterliydi).

**Flutter**
5. `features/auth` (domain / data / application / presentation), `core/storage/token_storage.dart` (`flutter_secure_storage` 11.2.0), giriş ekranı (telefon/geniş, çift tıklama kilidi, örnek veri modunda demo roller).
6. `AuthInterceptor`: Bearer, 401'de tek seferlik yenileme, eşzamanlı 401'lerde tek yenileme. Testle bulunan kilitlenme (tekrar deneme aynı Dio'dan gidip yine 401 alınca kuyruk kendini bekliyordu) ayrı Dio ile düzeltildi.
7. Router koruması (`auth_redirect.dart`), bayide Sepet / müşteri seçimi / sepete ekle yok ve müşterisi sabit, hesap menüsü ve çıkış, kullanıcı değişince sepet ve müşteri temizlenir.

### §8 güvenlik maddeleri (bu fazla ilgili olanlar)
- [x] Şifreler `PasswordHasher` ile hash'leniyor; gerekirse girişte yeni parametrelerle yeniden hash'leniyor.
- [x] Başarısız girişte geçici kilit; mesaj "E-posta veya şifre hatalı."
- [x] Access token 15 dk; refresh token rotasyonlu ve veritabanında hash'li.
- [x] Her controller'da kimlik zorunlu + rol politikası. Nesne bazlı yetki (bayi yalnızca kendi kaydı): bu fazda bayiye açık veri ucu yok; Faz 3–5'te sorgu içinde uygulanacak.
- [x] Flutter'daki rol kontrolü yalnızca arayüz için; asıl kontrol sunucuda.
- [x] DTO'lar yalnızca izinli alanları kabul ediyor (kilit, sayaç, hash dışarıdan gelmez); FluentValidation.
- [x] Sayfalama üst sınırı (`pageSize` en fazla 100).
- [x] Rate limiting: giriş 5/dk, yenileme 30/dk (IP başına).
- [x] Gizli anahtar repoda yok (`Jwt:Key` user-secrets; testler rastgele anahtar üretiyor).
- [x] Loglarda ve AuditLogs'ta şifre, token, e-posta yok.
- [x] Token `flutter_secure_storage`'da (web riski D-026'da).
- [x] Uygulamaya gömülü gizli anahtar yok (demo şifresi yalnızca sahte veri modunda).

### Bilinen eksikler / notlar
- Pasif yapılan kullanıcının elindeki access token en fazla 15 dk daha geçerli (D-025).
- Sunucu ters vekil (proxy) arkasına konursa rate limiting için gerçek IP'yi okuyan `ForwardedHeaders` ayarı gerekir (Faz 10).
- Geçersiz enum değeri (`"role": "Kral"`) MVC'nin İngilizce JSON hata mesajıyla 400 döner; Faz 6'da yönetim ekranı yapılırken Türkçeleştirilebilir.
- ~~`Users.FullName` sütununda uzunluk sınırı yok~~ Düzeltme: sütun InitialCreate'ten beri `nvarchar(200)` (genel kural `AppDbContext`: string en fazla 200). Sınır artık `UserConfiguration`'da da açıkça yazılı; migration gerekmedi.
- Kullanıcı yönetim ekranı Faz 6'da (D-027); şimdilik Swagger.

## Faz 3 öncesi düzeltmeler (2026-12-16)

### Doğrulama
| Kontrol | Sonuç |
|---|---|
| `dotnet build` | 0 uyarı, 0 hata (Debug + Release) |
| `dotnet test` | 153 test (71 birim + 82 entegrasyon); önceki 133 |
| `flutter analyze` / `flutter test` | Temiz / 88 test; önceki 77 |
| `flutter build web --release --dart-define=USE_FAKE_API=false` + `tool/check_release_bundle.dart` | Temiz: 20 dosyada demo bilgisi yok |
| `dotnet ef migrations has-pending-model-changes` | Değişiklik yok (FullName için migration gerekmedi) |
| `dotnet list package --vulnerable` | Temiz |

### Yapılanlar
1. **Release güvenliği:**
   - `USE_FAKE_API` release'te varsayılan olarak false.
   - Release derlemede true verilirse `ensureSafeConfig` hata fırlatır ve uygulama açılmaz.
   - Demo şifresi ve hesapları `kReleaseMode` sabitine bağlandı; derleyici bunları release pakete koymaz. Sahte modla alınan release derlemede de elle denendi, temiz.
   - `tool/check_release_bundle.dart` derleme çıktısında demo şifresini ve demo e-postalarını arar. CI'da her push'ta çalışır. Negatif denemede (pakette şifre varken) çıkış kodu 1 verdi.
   - Testler: `test/core/env_test.dart`.
2. **Çoklu sekme (D-029):**
   - Değiştirilmiş refresh token 30 sn içinde tekrar gelirse yalnızca 401 döner. Sonra gelirse tüm oturumlar kapanır.
   - Flutter, yenilemeden önce ve 401'den sonra (500 ms bekleyip) depoya bakar; daha yeni bir oturum varsa onu kullanır.
   - Testler: tolerans içinde (0/10/30 sn), sonrası (31 sn, diğer cihaz dahil), 6 Flutter senaryosu ve 401 → depodaki token → tekrar deneme.
   - Mevcut rotasyon testi saati 31 sn ilerletecek şekilde güncellendi; iddiaları aynı.
   - **Bulunan hata:** eski kodla aynı token'la eşzamanlı yenilemede kaybeden istek kazananın oturumunu da kapatıyordu. Eski kodla test kırmızıydı, şimdi düzeldi.
3. **Personel sipariş girebilir:**
   - `CanPlaceOrders` zaten Admin, Personel ve Satış Temsilcisi'ni kapsıyordu. Kullanıcı onayıyla D-028'deki not kesinleşti.
   - `PolicyTests`: üç politika × dört rol, ayrıca tokensız 401.
4. **FullName:** `HasMaxLength(200)` açıkça yazıldı, model testi eklendi. Şema zaten `nvarchar(200)` olduğu için migration boş çıkardı, eklenmedi.

### Uçtan uca deneme (gerçek API, LocalDB, https://localhost:7001)
`Jwt:Key` (48 rastgele bayt) ve seed şifreleri (rastgele) user-secrets'a kaydedildi; repoda değil.

| Deneme | Sonuç |
|---|---|
| `/health` | Healthy (migration + seed açılışta) |
| admin girişi → `/auth/me` | 200 · Admin · `/users` 200 |
| personel girişi | 200 · Staff · `/users` 403 |
| satış temsilcisi girişi | 200 · SalesRep · `/users` 403 |
| bayi girişi | 200 · Dealer · `customerId` 4 · `/users` 403 |
| yanlış şifre | 401 "E-posta veya şifre hatalı." |
| 6. giriş denemesi (1 dk içinde) | 429 (rate limiting çalışıyor) |
| yenile → eski token hemen tekrar → yeni token | 200 → 401 → 200 (tolerans, oturum açık) |
| Flutter release web (Chrome, `USE_FAKE_API=false`, kullanıcı elle denedi) | ✅ admin, satış temsilcisi ve bayi girişi başarılı; sekmeler doğru (admin/satış: Sepet + "Müşteri seç" var, bayi: ikisi de yok; kullanıcı teyidi). API günlüğü: tarayıcıdan `login` 200, `me` 200, `logout` 204, CORS ön kontrolleri 204 |
| Girişten sonraki veri çağrıları | `/products`, `/customers`, `/orders` → 404: uçlar henüz yok (Faz 3, 4, 5). Beklenen durum |

Notlar:
- Geliştirme sertifikasına güvenildi (`dotnet dev-certs https --trust`, kullanıcı onayıyla).
- `flutter test --platform chrome` bu bilgisayarda yüklenmiyor; en basit test de 3 dk zaman aşımına uğruyor ("stalled CanvasKit WASM fetch"). Bu yüzden Chrome denemesi otomatik test yerine elle yapıldı. Faz 5'teki `integration_test` akışından önce incelenecek; yoldaki "Masaüstü" ya da CanvasKit indirmesi olabilir.
- `flutter run -d chrome`, etkileşimsiz arka plan oturumunda girdi akışı kapanınca uygulamayı kapatıyor. Elle deneme için release web derlemesi yerel sunucuyla yayınlandı.

## Açık sorular (ilgili fazda sorulacak)
- Stok takibi yapılacak mı? Stok yoksa sipariş engellenecek mi? (Faz 5)
- Minimum sipariş tutarı veya koli zorunluluğu? (Faz 5)
- İskonto satır bazında mı, sipariş bazında mı? (Faz 4)
- Sipariş bildirimi e-posta/WhatsApp ile olacak mı? (Faz 5)
- Mevcut ürün listesinin Excel sütunları? (Faz 6)

Yanıtlanan: Bayiler sipariş vermez, yalnızca görüntüler (2026-12-16, D-028).

## Sıradaki adım
1. **Faz 3 planı** (onaylandı 2026-12-16; kullanıcı kararı: fiyat Faz 3'te sunucuda çözülür):
   1. **Backend okuma altyapısı:** `ICurrentUser`'a `Role` ve `CustomerId` (token claim'lerinden). `CatalogQueryService` (düz servis kalıbı). `PriceResolver`: müşteriye özel fiyat → müşterinin fiyat listesi (`ValidFrom`/`ValidTo`) → varsayılan liste → `BasePrice`; tek sorgu, N+1 yok; birim testli.
   2. **Uçlar** (hepsi kimlikli):
      - `GET /products`: `page`, `pageSize` (en fazla 100), `search`, `brandId`, `categoryId` (alt kategoriler dahil), `sort`, `customerId`.
      - `customerId`: temsilci yalnızca kendi müşterisini verebilir, aksi 403. Bayide yok sayılır, her zaman kendi müşterisi kullanılır.
      - `GET /products/{barcode}`, `GET /brands`, `GET /categories`.
      - Arama: Türkçe harmanlama (`Turkish_100_CI_AI`) ve barkod önek araması.
      - Bayiye `basePrice` gönderilmez.
      - Görseller statik klasörden, mutlak `imageUrl` ile. Thumbnail Faz 6'da SkiaSharp (MIT) ile; ImageSharp lisansı uygun değil.
      - Entegrasyon testleri: 200/401/400/404, nesne bazlı yetki, Türkçe arama, fiyat sıralaması.
   3. **Flutter veri katmanı:**
      - Sayfalı `ProductRepository`.
      - DTO'da para string veya sayı olarak gelebilir, kuruşa çevrilirken `double` kullanılmaz.
      - Brand/category id + ad.
      - Fake repository geçerli EAN-13 barkod kullanır, filtre ve sayfalamayı kendi yapar.
   4. **Flutter sunum:**
      - Sonsuz kaydırma.
      - 300 ms gecikmeli sunucu araması.
      - Kategori ve marka listeleri API'den.
      - Müşteri değişince liste yenilenir.
      - Sepet satırı ürün özetini kendisi tutar (sayfalamayla uyum).
      - Katalogda fiyat sunucudan gelir.
      - Ürün detayındaki 840 değeri `Breakpoints` sabitine bağlanır.
   5. **Bitti tanımı:**
      - Chrome'da gerçek API ile katalog açılıyor; arama, filtre ve sayfalama çalışıyor.
      - Telefon, tablet ve web yerleşimi doğru.
      - Bölüm 7 komutları temiz.
      - Yeni kararlar: D-030 para JSON biçimi, D-031 görsel sunumu, D-032 sunucuda fiyat çözümü.
