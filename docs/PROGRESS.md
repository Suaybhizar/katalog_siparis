# İlerleme

Her oturumun sonunda güncellenir. Kurallar ve faz tanımları: [CLAUDE.md](../CLAUDE.md) §6.
Kararlar ve gerekçeleri: [DECISIONS.md](DECISIONS.md).

**Son güncelleme:** 2027-01-02 · **Son biten faz:** 12 · **Açık kalan:** 7 (gerçek telefonda deneme); Faz 6, 8, 9, 10, 11'in elle denemeleri; yayın ayarları (aşağıda)

## Faz durumu

| Faz | İçerik | Durum |
|---|---|---|
| 0 | Hazırlık, durum raporu, belgeler | ✅ Tamamlandı (2026-12-16) |
| 1 | Backend iskeleti, DbContext, migration, seed, `/health` | ✅ Tamamlandı (2026-12-16) |
| 2 | Kimlik doğrulama, JWT + refresh token, roller | ✅ Tamamlandı (2026-12-16) |
| 3 | Katalog API'den (arama, filtre, sayfalama, görseller) | ✅ Tamamlandı (2026-12-17) |
| 4 | Müşteriler ve fiyatlandırma | ✅ Tamamlandı (2026-12-17) |
| 5 | Sepet ve sipariş, idempotency, durum akışı | ✅ Tamamlandı (2026-12-23) |
| 5B | Sipariş düzeltmeleri: bayi sepeti, adet bazlı miktar, bayinin onaydan önce iptali | ✅ Tamamlandı (2026-12-23) |
| 6 | Yönetim, Excel aktarımı, görsel yükleme | ✅ Tamamlandı (2026-12-24); elle deneme bekliyor. Plan: [faz-6-plan.md](faz-6-plan.md) |
| 7 | Barkod okuma | 🟡 Emülatörde doğrulandı (2026-12-26); gerçek telefonda deneme bekliyor. Plan: [faz-7-plan.md](faz-7-plan.md) |
| 8 | Çevrimdışı katalog ve sipariş kuyruğu (Android) | ✅ Tamamlandı (2026-12-27); gerçek telefonda deneme bekliyor. Plan: [faz-8-plan.md](faz-8-plan.md) |
| 9 | Raporlar ve grafikler | ✅ Tamamlandı (2026-12-29); elle deneme bekliyor. Plan: [faz-9-plan.md](faz-9-plan.md) |
| 10 | Sağlamlaştırma, güvenlik denetimi, release | ✅ Tamamlandı (2026-12-29); elle deneme ve CI çalışması (push) bekliyor. Plan: [faz-10-plan.md](faz-10-plan.md) |
| 11 | Yönetici izniyle müdahale (Personel, Satış Temsilcisi) | ✅ Tamamlandı (2027-01-01); elle deneme bekliyor. Plan: [faz-11-plan.md](faz-11-plan.md) |
| 12 | Uygulama içi güncelleme, uluslararası güvenlik standartları | ✅ Tamamlandı (2027-01-02); ilk gerçek yayın kullanıcının ayarlarını bekliyor. Plan: [faz-12-plan.md](faz-12-plan.md), inceleme: [faz-12-inceleme.md](faz-12-inceleme.md) |

**Sıradaki adım (kullanıcı):** sunucuyu kurmak ([DEPLOYMENT.md](DEPLOYMENT.md)), `tool/setup_release_signing.ps1` çalıştırmak ([KURULUM.md](KURULUM.md)), 0.12.0'ı cihazlara elden kurmak. Bunlar olmadan CI sürüm yayınlamaz.
**Sonraki faz önerisi:** yönetici hesapları için iki adımlı giriş (MFA).

### Faz 12'de emülatörde denenen güncelleme (2027-01-02)
- Kurulu 0.11.0 (build 2), yerel bir sunucudan build 3'e güncellendi. Oturum ve internetsiz girilmiş bekleyen sipariş kaldı; sunucu açılınca sipariş bir kez gönderildi.
- SHA-256'sı tutmayan, başka anahtarla imzalı ve daha yeni olmayan paketler reddedildi. İndirme isteklerinde oturum belirteci yok.
- Build 3, aynı kodun sürüm numarası yükseltilmiş kopyasıydı. GitHub'dan gerçek yayın ve gerçek telefon denenmedi.

🟡 = kısmen yapıldı; faz tamamlanmış sayılmaz.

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
| Android `applicationId` | `com.sirketadi.katalog_siparis` (yer tutucu) | Gerçek şirket kimliği | ✅ Faz 10: `com.suaybhizar.katalogsiparis` |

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

## Faz 3 — Katalog API'den (2026-12-17)

### Bitti tanımı
| Madde | Sonuç |
|---|---|
| Chrome'da gerçek API ile katalog açılıyor; arama, filtre, sayfalama çalışıyor | ✅ Kullanıcı Chrome'da denedi (admin, satış temsilcisi, bayi); API düzeyi aşağıda |
| Telefon / tablet / web yerleşimi doğru | ✅ Widget testleri: 390, 800, 1280, 1440 px · Chrome'da 390 / 800 px ve geniş ekran ✅ (kullanıcı) |
| `dotnet build` / `dotnet test` | 0 uyarı, 0 hata (Debug + Release) / 256 test (115 birim + 141 entegrasyon); önceki 153 |
| `flutter analyze` / `flutter test` | Temiz / 115 test; önceki 88 |
| `flutter build web --release --dart-define=USE_FAKE_API=false` + `check_release_bundle` | Başarılı / temiz |
| `has-pending-model-changes` / `list package --vulnerable` | Değişiklik yok / temiz |
| Kararlar | D-030 para JSON'u, D-031 görseller, D-032 sunucuda fiyat, D-033 sepet ürün özeti, D-034 arama ve sıralama harmanlaması |

### Yapılanlar
**Backend**
1. `ICurrentUser`'a `Role` ve `CustomerId` eklendi; değerler token claim'lerinden okunuyor. Rol yalnızca tam adıyla kabul ediliyor, "4" gibi sayısal değer reddediliyor.
2. Fiyat çözümleme (`PricePriority`, `PriceResolver`) D-032'deki kurala göre yazıldı. Ayrıntılar:
   - Liste geçerlilik penceresi dikkate alınıyor.
   - Bir sayfa ürün tek SQL sorgusuyla geliyor (`COALESCE` ve ilişkili alt sorgular); fiyata göre sıralama aynı ifadeyi kullanıyor.
   - Birim testleri ve seed verisiyle entegrasyon testleri var. N+1 olmadığı sorgu sayılarak test ediliyor.
3. Uçlar: `GET /products`, `GET /products/{barcode}`, `GET /brands`, `GET /categories`. Ayrıntılar:
   - `/products` sayfalama, arama, marka, alt kategoriler dahil kategori, sıralama, `customerId` ve `barcodes` parametrelerini alıyor.
   - Nesne bazlı yetki sorgudan önce uygulanıyor. `ForbiddenException` 403'e çevriliyor.
   - Para alanları metin olarak dönüyor (D-030).
4. Türkçe arama ve sıralama (D-034). `ProductNameTurkishCollation` migration'ı geliştirme veritabanına uygulandı; veri korundu.
5. Görseller anonim statik dosya olarak sunuluyor (D-031); görsel klasörü `.gitignore`'da.

**Flutter**
6. Veri katmanı:
   - `ProductRepository` sayfalı hale geldi; müşteriye göre fiyat, barkod listesi, marka ve kategori sorguları eklendi.
   - `parseMoneyToKurus` tutarı metin üzerinden çeviriyor, `double` kullanmıyor.
   - EAN-13 yardımcısı (`core/barcode`) eklendi.
   - Sahte katalog seed ile aynı: 30 ürün ve geçerli barkodlar. Sunucu gibi filtreliyor, arıyor, fiyat çözüyor ve sayfalıyor.
7. Sunum:
   - `CatalogController` ile sonsuz kaydırma. Filtre değişince eski yanıt atılıyor; sonraki sayfa yüklenemezse "Tekrar dene" çıkıyor.
   - Arama 300 ms gecikmeli ve sunucuda.
   - Kategoriler ve markalar API'den geliyor; alt kategoriler girintili, marka menüsü yeni.
   - Ürün detayındaki 840 ve 1180 sabitleri `Breakpoints`'e taşındı.
8. Sepet ürün özetini tutuyor. Müşteri değişince fiyatlar tek istekle yenileniyor; yenileme başarısız olursa sipariş gönderilemiyor (D-033).
9. İstemci tarafındaki fiyat çözümü (`CustomerPricing`, `getPricing`) ve testi kaldırıldı. Aynı kural backend testlerinde ve `fake_product_repository_test`'te test ediliyor.

### Uçtan uca deneme (gerçek API, LocalDB, https://localhost:7001, 2026-12-17)
| Deneme | Sonuç |
|---|---|
| Açılışta migration | `ProductNameTurkishCollation` uygulandı, `Products.Name` = `Turkish_100_CI_AI`, 30 ürün yerinde |
| 4 rol girişi / tokensız `/products` | 200 / 401 |
| Liste, sayfa 2, `pageSize=101` | 30 ürün, ilk "Allık Pembe" / 10 öğe / 400 |
| Arama | "sampuan" ve "ŞAMPUAN" → 2 sonuç; "ISLAK" → 1; "goz" → 2; "ornek marka c" → 8; "86900000001" → 10; "%" → 0 |
| Kategori "Cilt Bakımı" | 10 ürün, Güneş Bakımı (alt kategori) dahil |
| Admin + C001, ürün 1 | `"75.00"` Special, basePrice `"89.90"` |
| Bayi, `customerId` başka müşteri | `"75.00"` (kendi fiyatı), `basePrice` yok |
| Temsilci + C001 / C004 / olmayan müşteri | 200 / 403 / 403 |
| Admin + olmayan müşteri | 404 "Müşteri bulunamadı." |
| `priceAsc` (C001) | Çözülmüş fiyata göre sıralı |
| `barcodes` (C001) | Krem 75.00 Special, maskara 107.10 CustomerList |
| Görsel (Origin: localhost:8080) | 200 image/jpeg, CORS izni, `Cache-Control: public, max-age=86400`; olmayan dosya ve `..%2F` → 404 |
| Giriş rate limiting | Betik bir dakika içinde ikinci kez çalışınca 429 (5/dk sınırı çalışıyor) |
| Flutter release web (Chrome, kullanıcı elle denedi) | Katalog, Güneş Bakımı alt kategorisi, marka filtresi, görseller (olmayan görselde yer tutucu), rol bazlı fiyat (admin ₺164,00 · bayi ₺147,60 liste fiyatı) çalışıyor. **Hata bulundu ve düzeltildi:** çıkış/girişten sonra önceki kullanıcının katalog sonucu yeni kullanıcıya gösteriliyordu (bayi, yöneticinin fiyatlarını gördü). Sebep: sorgu aynı kaldığı için sağlayıcılar yeniden istek atmıyordu. Düzeltme `catalogSessionProvider` (aşağıda). Düzeltilmiş derlemeyle yeniden deneme ✅ bayi ilk sayfada 4 fiyat API ile aynı (89,00 genel liste · 147,60 / 53,91 bayi listesi · 59,90 genel liste) |

Örnek görseller (3 adet) yalnızca yerel `storage` klasörüne üretildi; repoda değil.

### §8 güvenlik maddeleri (bu fazla ilgili olanlar)
- [x] Nesne bazlı yetki sorguda: bayi yalnızca kendi fiyatı, `basePrice` gizli; temsilci yalnızca atanmış müşteriler (403, varlık sızdırılmaz).
- [x] Fiyat istemciden alınmıyor, sunucuda çözülüyor; sepet tutarı önizleme.
- [x] Sayfalama üst sınırı 100; `barcodes` en fazla 100; arama en fazla 100 karakter.
- [x] Ham SQL yok; `LIKE` kalıbında `%`, `_` ve `[` kaçışlanıyor (testli).
- [x] Statik dosyada yalnızca görsel uzantıları sunuluyor; klasör dışına çıkan yol 404 (testli). Görseller bilerek anonim (D-031).
- [x] Tüm katalog uçları kimlik istiyor (401 testli).

### Bilinen eksikler / notlar
- Doğrulama hatalarında alan adı katalog sorgusunda `PageSize` (FluentValidation), kullanıcı listesinde `pageSize` (`Paging.Validate`). İstemci yalnızca ilk mesajı gösterdiği için etkisi yok; Faz 6'da form alanlarıyla eşleştirme gerekince tek biçime getirilecek.
- Üretimde `Images:PublicBaseUrl` doldurulmalı (proxy arkasında host başlığına güvenilmez, Faz 10).
- Müşteri değiştirilip katalog yeniden yüklenmeden önceki kısa anda eski listeden ürün eklenirse satır eski fiyatla girer. Faz 5'te sipariş toplamını sunucu hesaplayacağı için siparişe yansımaz.
- API modunda bayinin seçili müşterisi, `/customers` ucu Faz 4'te gelene kadar boş kalır. Fiyat yine doğrudur, çünkü sunucu bayide token'daki müşteriyi kullanır.
- Katalog sağlayıcıları (liste, marka, kategori, ürün detayı) oturumdaki kullanıcının kimliğini (`catalogSessionProvider`) izler. Kullanıcı değişince sorgu aynı olsa da yeniden istek gider; token yenilenmesi istek göndermez (testli). Sebep: Chrome denemesinde bayinin, önceki oturumdaki yöneticinin fiyatlarını görmesi.
- Görseller `Cache-Control: max-age=86400` ile sunuluyor; aynı barkodla görsel değişince tarayıcı eskisini bir güne kadar gösterir (Chrome denemesinde görüldü). Faz 6'da görsel yüklemeyle birlikte `imageUrl`'e sürüm eklenecek (`?v=<güncellenme zamanı>`).
- "C001 ile eşleşen müşteri yok": `/customers` ucu Faz 4'te geliyor, şimdilik beklenen davranış.
- "Önerilen" sıralaması ve kategori yanındaki ürün sayıları kaldırıldı (sunucuda karşılığı yok).

## Faz 4 — Müşteriler ve fiyatlandırma (2026-12-17)

Plan ve görev sırası: [faz-4-plan.md](faz-4-plan.md) (15 görevin hepsi ✅).

### Bitti tanımı
| Madde | Kanıt |
|---|---|
| Fiyat önceliği birim testleriyle kanıtlandı | `PricePriorityTests` ve `LineAmountsTests` (birim). `PriceResolverTests` ve `PricingFlowTests` (entegrasyon): yönetim uçlarıyla kurulan veri katalog fiyatını sırayla değiştiriyor (özel → müşteri listesi → varsayılan → temel; süresi dolmuş liste atlanıyor; özel fiyat silinince liste fiyatına dönülüyor; bayi yalnızca kendi fiyatını görüyor). Mutasyon denemesi: `ValidTo` kuralı bozulunca test 6. adımda kırıldı. |
| `dotnet build` / `dotnet test` | 0 uyarı, 0 hata / 405 test (169 birim + 236 entegrasyon); önceki 256 |
| `flutter analyze` / `flutter test` | Temiz / 274 test; önceki 115 |
| `has-pending-model-changes` / `list package --vulnerable` | Değişiklik yok / temiz |
| Kararlar | D-035 satır iskontosu, D-036 müşteri erişim kapsamı ve tek varsayılan liste, D-037 Istanbul saati ve para girişi, D-038 yönetim ekranlarında ürün kimliği ve katalog yenileme |

### Yapılanlar
**Backend**
1. `LineAmounts`: brüt → satır iskontosu → net → KDV, her adım 2 hane `AwayFromZero` (D-035). `OrderItems.DiscountRate` ve `LineDiscount` alanları check constraint'leriyle eklendi (migration `OrderItemDiscount`).
2. `CustomerAccess`: müşteri görünürlüğü tek yerde (D-036). Katalogdaki müşteri fiyatı isteği de bu kuralı kullanıyor.
3. Müşteri API'si (`/customers`):
   - Sayfalı, Türkçe harf duyarsız arama (`ICustomerSearch`, D-034 harmanlamaları).
   - Ayrıntı, ekleme (silinmiş kodu geri getirir, D-024), RowVersion'lı güncelleme (409) ve soft delete.
   - Yazma yalnızca Admin'e açık; görünmeyen müşteri için 404 döner. Kişisel veri değişikliği ve ayrıntı görüntüleme AuditLogs'a yazılıyor; değerler yazılmıyor, yalnızca dolu/boş bilgisi tutuluyor.
   - `GET /users?role=&isActive=` filtresi eklendi (temsilci seçici için).
   - Hata düzeltmesi: temsilcisi pasif olan müşteri, temsilci değiştirilmeden düzenlenebiliyor.
4. Fiyat listesi API'si (`/price-lists`):
   - Okuma Admin ve Personel'e, yazma Admin'e açık.
   - Tek varsayılan liste aynı işlemde sağlanıyor; varsayılan işaret doğrudan kaldırılamıyor.
   - Varsayılan veya aktif müşteriye atanmış liste silinemiyor (409).
   - Kalemler sayfalı ve aranabilir; ekle/güncelle (upsert) ve sil var.
5. Müşteriye özel fiyat API'si (`/customers/{id}/prices`): yalnızca Admin'e açık. Her satır, özel fiyat olmasaydı geçerli olacak fiyatı ve kaynağını da (`FallbackPrice`, `FallbackSource`) döndürüyor.
6. Katalogdaki ürün bilgisine `Id` eklendi (D-038).

**Flutter**
7. Müşteri seçimi API'den geliyor: sayfalı ve sunucuda Türkçe arama. Bayinin kendi kaydı müşteri listesinden okunuyor.
8. Yönetim sekmesi yalnızca Admin'e görünüyor; `/admin/...` rotaları yönlendirmede korunuyor. Arayüzdeki bu gizleme yalnızca görünüm içindir; asıl kontrolü sunucu yapıyor ve yetkisiz isteğe 403 dönüyor.
9. Müşteri yönetimi:
   - Liste ve ekle/düzenle formu: fiyat listesi ve temsilci seçici, sunucunun alan hataları, 409 için "Kayıt değişmiş" diyaloğu, kaydet düğmesi hep görünür.
   - Silme onayı.
10. Fiyat listeleri:
    - Liste ekranı ("Varsayılan" ve "Geçerli değil" etiketleri).
    - Form: ilk ve son geçerli gün seçimi Istanbul gününe göre (D-037); ad çakışması alan altında gösteriliyor.
    - Ürün fiyatları ekranı: arama, sonsuz kaydırma, ürün seçici, `1.234,56` biçiminde fiyat girişi.
11. Müşteriye özel fiyatlar müşteri formundan açılıyor; her satırda "Özel fiyat olmasa: … (kaynak)" bilgisi var. Herhangi bir fiyat değişince katalog ve ürün detayı yenileniyor.

### §8 güvenlik maddeleri (bu fazla ilgili olanlar)
- [x] Her yeni uçta `[Authorize]` ve politika var; 401, 403, 400, 404 ve 409 testleri yazıldı.
- [x] Nesne bazlı yetki sorguda uygulanıyor (`CustomerAccess`): bayi ve temsilci başkasının müşterisini göremiyor, müşterinin var olup olmadığı da sızmıyor (404).
- [x] Flutter'daki Yönetim gizlemesi yalnızca arayüz için; sunucu 403 dönüyor (testli).
- [x] DTO'lar yalnızca izinli alanları alıyor, girdiler FluentValidation ile doğrulanıyor, ham SQL yok. Aramada `%`, `_` ve `[` kaçışlanıyor.
- [x] Yeni listelerde `pageSize` en fazla 100, arama metni en fazla 100 karakter.
- [x] Fiyatı istemciden yalnızca yöneticinin yönetim ucu alıyor; sipariş toplamına girmiyor.
- [x] KVKK: müşteri kişisel verisi değişince ve ayrıntı görüntülenince AuditLogs'a yazılıyor; değerler değil, yalnızca alanın dolu/boş bilgisi tutuluyor. Loglarda VKN ve telefon yok.
- [x] `dotnet list package --vulnerable` temiz; yeni paket eklenmedi.

### Bilinen eksikler / notlar
- `OrderItemDiscount` migration'ı geliştirme veritabanına henüz uygulanmadı; API bir sonraki açılışta uygular.
- Bu fazda gerçek API ile elle uçtan uca deneme yapılmadı. Aynı akış `PricingFlowTests` ile gerçek HTTP ve LocalDB test veritabanı üzerinde doğrulanıyor. Chrome'da Admin ile müşteri, fiyat listesi ve özel fiyat girip katalogda fiyat kaynağının değiştiğini görmek önerilir.
- Varsayılan liste değiştirilirken bağlantı hatası olursa yeniden deneme 409 alabilir (D-036, kabul edilen risk).
- Sahte modda müşteri ve fiyat listesi verileri ayrı bellekte tutuluyor. Sahte modda yeni eklenen liste, müşteri formundaki seçicide görünmez; gerçek API'de görünür. Sahte modda pasif temsilci "#99 (Pasif)" olarak görünür; gerçek API adını döndürür.
- Personel fiyat listelerini API'den okuyabilir, ama Yönetim sekmesi şimdilik yalnızca Admin'de. Personel için salt okunur ekran gerekirse Faz 6'da eklenebilir.

## Faz 5 — 1. parça: sipariş durum akışı (2026-12-23)

### Yapılanlar
- **Domain:** `OrderWorkflow` (geçiş matrisi + rol/sahiplik kuralı), `Order.ChangeStatus` (geçmiş kaydı, `SubmittedAt`). Ayrıntı: D-039.
- **API:** `GET /api/v1/orders/{id}` (satırlar, sunucu toplamları, durum geçmişi, `allowedTransitions`), `POST /api/v1/orders/{id}/status` (`toStatus`, `note`). Geçersiz geçiş 409, yetkisiz geçiş 403, görünmeyen sipariş 404, doğrulama hatası 400. Tarihler JSON'da UTC ("Z").
- **Migration `OrderStatusConstraints`:** durum sütunlarına check constraint (yalnızca bilinen değerler, `FromStatus <> ToStatus`).
- **Flutter:** sipariş detayında mevcut durum, izin verilen sonraki adım düğmeleri (istek sürerken kilitli; iptal onay penceresi ve isteğe bağlı neden), durum geçmişi (Istanbul saati). Telefonda tek sütun, geniş ekranda iki sütun. Sahte depo aynı kuralları uygular; `ApiOrderRepository` detay ve durum geçişini API'ye bağlar.

### Doğrulama
| Kontrol | Sonuç |
|---|---|
| `dotnet build` | 0 uyarı, 0 hata |
| `dotnet test` | 185 birim + 258 entegrasyon geçti (yeni: geçiş matrisi, rol kuralları, validator, model kısıtı; 401/403/404/409/400, tam akış, geçmiş, DB kısıtı) |
| `flutter analyze` | No issues found |
| `flutter test` | 290 test geçti (yeni: iş kuralları, sahte depo, API JSON, detay ekranı telefon/geniş) |

### Güvenlik (§8)
- [x] Her uçta `[Authorize]`; nesne bazlı yetki sorguda (`OrderAccess`). Bayi başka müşterinin siparişini göremez (404), kendi siparişini değiştiremez (403). Testli.
- [x] Flutter düğmeleri yalnızca sunucunun döndürdüğü `allowedTransitions` ile çiziliyor; asıl kontrol sunucuda.
- [x] Girdi FluentValidation ile doğrulanıyor; enum sayı olarak kabul edilmiyor; not en fazla 500 karakter.
- [x] Yeni paket eklenmedi.

### Bilinen eksikler / notlar
- ~~Sipariş oluşturma, sipariş listesi ve idempotency henüz yok~~ **Çözüldü:** `POST /orders`, `GET /orders` ve idempotency eklendi, Flutter API'ye bağlandı (aşağıdaki Faz 5 kapanış bölümü).
- ~~Sunucu toplamları ve iskonto ekranda yok~~ **Çözüldü:** detay ekranı sunucu toplamlarını ve iskonto satırını gösteriyor.
- `OrderStatusConstraints` ve `OrderItemDiscount` migration'ları geliştirme veritabanına henüz uygulanmadı; API ilk açılışta uygular.

## Faz 5 — Kapanış (2026-12-23)

### Bitti tanımı
| Madde | Kanıt |
|---|---|
| Çift gönderimde tek sipariş | `OrderCreateTests`: `Same_key_returns_existing_order_with_200`, `Concurrent_requests_with_same_key_create_one_order`, `Key_of_another_user_returns_409` |
| Geçersiz durum geçişi reddediliyor | `OrderStatusTests` (409) + `OrderWorkflow` birim testleri |
| Giriş → katalog → sepet → sipariş → liste → detay | `integration_test/order_flow_test.dart` (aşağıya bak) |

### Doğrulama
| Kontrol | Sonuç |
|---|---|
| `dotnet build` | 0 hata |
| `dotnet test` | 205 birim + 283 entegrasyon geçti |
| `flutter analyze` | No issues found (`integration_test/` dahil) |
| `flutter test` | 305 test geçti |
| `dotnet list package --vulnerable` | Tüm projelerde güvenlik açığı olan paket yok |
| `flutter test integration_test` | **Çalıştırılamadı:** bağlı Android cihaz/emülatör yok; Windows masaüstü projesi yapılandırılmamış; Chrome'da testler bu bilgisayarda yüklenmiyor. Aynı akış geçici olarak sıradan widget testi olarak çalıştırıldı ve geçti (dosya silindi). Cihaz bağlanınca: `flutter test integration_test -d <id>`. CI'ya eklenmedi (cihaz gerektirir). |

### Güvenlik (§8)
- [x] Fiyat, KDV ve toplam istemciden alınmıyor: `Prices_come_from_server_and_client_price_fields_are_ignored`.
- [x] Nesne bazlı yetki: temsilci yalnızca atanmış müşterisi, bayi yalnızca kendi siparişleri (404/403); bayi sipariş veremez.
- [x] `pageSize` en fazla 100; girdi FluentValidation ile (boş/hatalı kalem 400, iskonto sınırı 400).
- [x] Yeni dış paket yok (`integration_test` Flutter SDK'sından).

### Bilinen eksikler
- İskontoyu kimin, en fazla yüzde kaç verebileceği iş sahibiyle netleşmedi (şu an sunucu sınırı geçerli).
- Stok, minimum sipariş tutarı, bildirim kapsam dışı.
- `integration_test` gerçek cihazda henüz koşulmadı.

## Faz 6 — Görsel yükleme (2026-12-23)
- API: `PUT /products/{barcode}/image` (D-041); Flutter veri katmanı ve ürün detayında yalnızca Admin'e görünen "Görsel yükle" düğmesi.
- Yeni paket: `image_picker` (Apache-2.0/BSD). Seçimde görsel en fazla 1600 px'e küçültülür.
- Bilinen eksik: gerçek cihazda galeri seçimi elle denenmedi. Çok büyük yazıda katalog, etiket ve sipariş paneli satırları taşabiliyor (bu işten önce de vardı, test yazı tipinde görüldü).

## Açık sorular (ilgili fazda sorulacak)
- Stok takibi yapılacak mı? Stok yoksa sipariş engellenecek mi? (Faz 5)
- Minimum sipariş tutarı? (Koli zorunluluğu yok, adet bazında: D-044.)
- Personel/Satış Temsilcisi müdahalesinde "yönetici izni" nasıl işleyecek: kalıcı yetki mi, her müdahalede Admin onayı mı? (Faz 11 başında)
- İskontoyu kim, en fazla yüzde kaç verebilir? (Faz 5)
- Sipariş bildirimi e-posta/WhatsApp ile olacak mı? (Faz 5)

Yanıtlanan: Hazır ürün Excel'i yok, uygulama şablon verir (2026-12-24, D-047). Bayi sepetle kendi adına sipariş verir; satış adet bazında (2026-12-23, D-044; D-028'in yerine). İskonto satır bazında, yüzde olarak (2026-12-17, D-035).

## Sipariş özeti raporu (2026-12-23, Faz 9'dan öne alındı)
- Sunucu: `GET /api/v1/reports/order-summary?from=yyyy-MM-dd&to=yyyy-MM-dd`, yalnızca Admin ve Personel (`StaffOrAdmin`). Günler Europe/Istanbul'a göre gruplanır, iki uç dahil, en fazla 366 gün. İptal edilen siparişler hariç. Ayrıntı: D-042.
- Uygulama: `features/reports` (Fake + Api repository). Yönetim → "Sipariş özeti": tarih aralığı seçici, hazır aralıklar (Son 7 gün, Son 30 gün, Bu ay), gün gün tablo ve genel toplam.
- Personel artık Yönetim sekmesini görüyor ama yalnızca raporları açabiliyor (`/admin` ve `/admin/reports/...`).
- Testler: birim testleri (Istanbul günü sınırı, gruplama), entegrasyon testleri (401, 403, 400, 200, iptal hariç), widget ve veri testleri. Flutter 348 ve backend 229 + 323 test geçiyor.

## Geliştirme veritabanı SQL Server'a taşındı (2026-12-23)
- Bağlantı dizesi `Server=SUAYB` (SQL Server 2025 Developer, Windows kimlik doğrulaması, SSMS 22) oldu. Testler LocalDB'de kaldı. Ayrıntı: D-043.
- API açılışta 4 migration'ı uyguladı ve seed'i yükledi: 15 tablo, 30 ürün, 5 müşteri, 4 kullanıcı. `/health` 200 döndü.
- LocalDB'deki eski `KatalogSiparis` veritabanı silinmedi.

## Kullanıcı geri bildirimi ve Faz 5B (2026-12-23)
- Kullanıcı, elle denediği diğer özelliklerin çalıştığını bildirdi. Eksik bulunanlar: bayide sepet yok, sepet koli bazında.
- Yeni istekler Faz 5B olarak eklendi (D-044): bayiye sepet ve sipariş verme, miktar adet bazında, bayi kendi siparişini Gönderildi durumundayken iptal edebilir. Bayinin durumu izlemesi zaten çalışıyor.
- Personel ve Satış Temsilcisinin yönetici izniyle müdahalesi kullanıcı isteğiyle en sona, Faz 11'e alındı; biçimi o zaman kararlaştırılacak. O zamana kadar mevcut kural (D-039) geçerli.

## Faz 5B — Sipariş düzeltmeleri (2026-12-23)
Plan: [faz-5B-plan.md](faz-5B-plan.md). Kararlar: D-044. Migration ve yeni paket yok.

### Bitti tanımı
- [x] Bayi kendi adına sipariş veriyor; müşterisi sunucuda kullanıcısından alınıyor (`OrderCreateTests`, `dealer_order_flow_test`).
- [x] Bayi başka müşteri adına veremiyor: 403, kayıt oluşmuyor.
- [x] Bayi Gönderildi durumundaki kendi siparişini iptal edebiliyor; siparişi firma girmiş olsa da (`OrderStatusTests`).
- [x] Başka geçiş (403/409) ve başkasının siparişi (404) reddediliyor; bütün geçiş matrisi birim testinde.
- [x] Sepette miktar adet bazında; koli içi yalnızca bilgi.

Testler (faz kapanışı): Flutter 355, backend 229 birim + 333 entegrasyon geçti. `flutter analyze` temiz, derleme uyarısız.

### Güvenlik (Bölüm 8)
- [x] Nesne bazlı yetki sunucuda, sorgu ve serviste; başka müşteri isteğinde müşterinin varlığı sızmıyor.
- [x] Fiyat ve toplam istemciden alınmıyor; bayi iskontosu 400 ile reddediliyor.
- [x] Açığı bilinen NuGet paketi yok.

### Bilinen eksik
- Kullanıcı bayi siparişini ve iptalini örnek veri modunda denedi, çalışıyor. Gerçek API ile henüz denenmedi.

### Elle denemede bulunan (düzeltildi)
- "Sipariş yöneticiye düşmüyor": uygulama düz `flutter run` ile örnek veri modunda açılmıştı; bu modda siparişler yalnızca o pencerenin belleğinde. Ayrıca sipariş listesi bir kez yükleniyor, yeni siparişi göstermiyordu. Artık Siparişler sekmesine dokununca yenileniyor ve üstte "Yenile" düğmesi var (testli).
- "İptal edilen sipariş özette kalıyor": rapor ekranı sekme değişince açık kalıyor ve eski veriyi gösteriyordu. Yönetim sekmesine dokununca yenileniyor; rapora durumlara göre dağılım eklendi (D-045).
- Siparişler listesine durum filtresi eklendi (Tümü, Onay bekleyen, Onaylanan, Hazırlanan, Sevk edilen, Teslim edilen, İptal edilen); süzme sunucuda, sonraki sayfalar da aynı filtreyle gelir.
- Son durum: Flutter 365, backend 230 birim testi geçiyor. Entegrasyonda 333 testin 332'si geçti; kalan `Kestrel_request_limit_is_reported_as_400`, geliştirme API'si açıkken 5000 portu dolu olduğu için kalıyor. API kapalıyken yeniden çalıştırılmalı.
- `Same_format_replaces_content_and_changes_version` (görsel yükleme) bir çalıştırmada kaldı, sonraki 5 çalıştırmada geçti. Faz 6'da nedeni bulundu ve düzeltildi (D-048).

## Faz 6 — Yönetim ve Excel aktarımı (2026-12-24)

Görevler: [faz-6-plan.md](faz-6-plan.md). Kararlar: D-046, D-047, D-048.

**Yapılanlar**
- **Sunucu:** ürün, marka ve kategori yönetim uçları; Excel ile ürün ve fiyat aktarımı, geçmiş, şablon ve hata raporu; küçük görsel; kullanıcı yanıtında bayinin müşteri unvanı.
- **Uygulama (yalnızca Admin):** Yönetim altında Ürünler, Marka ve kategoriler, Excel aktarımı, Kullanıcılar. Katalog kartlarında küçük görsel. Sayfalı liste parçaları `core/paging/`'de ortak.
- **Migration:** `CategoryRootNameUnique`. Geliştirme veritabanına henüz uygulanmadı; API ilk açılışta uygular. Tekrar eden üst kategori adı yok (2026-12-24'te bakıldı).

**Bitti tanımı**
- [x] Hatalı satırlı Excel'de rapor üretiliyor: `ImportTests.Ten_row_file_imports_valid_rows_and_reports_invalid_ones`
- [x] Geçerli satırlar aktarılıyor: aynı test (ekleme, güncelleme ve geri getirme ayrı doğrulanır)
- [x] Düzeltilen rapor yeniden yüklenebiliyor: `ImportTests.Corrected_error_file_can_be_uploaded_again`

**Güvenlik (Bölüm 8, bu fazın maddeleri)**
- [x] Yeni uçlar yalnızca Admin; diğer roller için 403 testleri
- [x] Girdiler doğrulanıyor, DTO'lar yalnızca izinli alanları alıyor
- [x] Dosya yükleme sınırları (görsel 2 MB, Excel 5 MB, tür ve imza, zip bombası)
- [x] Sayfalama en fazla 100; şifre yanıtlarda ve denetim kaydında yok
- [x] `dotnet list package --vulnerable --include-transitive` temiz

**Son doğrulama:** Flutter 467 test, `flutter analyze` temiz; backend 337 birim ve 421 entegrasyon testi geçti, uyarı yok. Web yayın derlemesi başarılı. **Android derlenemedi:** bu bilgisayarda Flutter Android SDK'yı bulamıyor.

**Henüz denenmedi:** ekranlar gerçek API ile Chrome'da ve Android cihazda elle açılmadı.

**Faz 10'a not:** ana `AndroidManifest.xml`'de internet izni görünmüyor; yayın sürümü sunucuya bağlanamayabilir, kontrol edilmeli.

## Faz 7 — Barkod okuma (2026-12-26)

Görevler: [faz-7-plan.md](faz-7-plan.md). Karar: D-049. Backend ve veritabanı değişmedi.

**Yapılanlar**
- `/scan` ekranı (katalogda arama alanının yanındaki düğme, tüm roller): web'de elle giriş ve USB okuyucu, Android'de ayrıca kamera ve fener. Okunan ürünün kartı müşteri fiyatıyla açılır; adet seçilip sepete eklenir, ekran sıradaki ürünü bekler.
- Kamera izni reddedilince açıklama, "Ayarları aç" ve "Tekrar dene"; elle giriş çalışmaya devam eder.
- CI'ya Android işi eklendi: APK derler, gereksiz izin olmadığını denetler.
- Yazarken bulunup düzeltilen eski sorun: dar ekranda ve büyük sistem yazısında katalog başlığı bozuluyor, sıralama satırı taşıyordu.

**Bitti tanımı**
- [x] Web'de manuel giriş var: `scan_screen_test` (web grubu)
- [x] Kamera izni yönetiliyor: ekran testli (`CameraProblemView`); emülatörde (Android 17, API 37) izin ver, reddet, kalıcı reddet → ayarlardan aç → geri dön denendi

**Güvenlik (Bölüm 8, bu fazın maddeleri)**
- [x] Yeni uç yok; müşteri fiyatı yetkisi sunucudaki mevcut kuralla
- [x] Barkod istemcide doğrulanıyor, fiyat ve toplam gönderilmiyor
- [x] Görüntü saklanmıyor ve sunucuya gönderilmiyor; yeni paketlerin lisansları MIT, BSD veya Apache 2.0
- [x] Birleşmiş manifest'te yalnızca beklenen izinler (kamera, internet, ağ durumu); kamera zorunlu değil. CI da izinleri denetler

**Son doğrulama:** Flutter 525 test geçti, `flutter analyze` temiz, web yayın derlemesi başarılı. `integration_test` emülatörde geçti.

**Emülatörde denenenler:** sanal kameraya verilen EAN-13 görseli okundu ve doğru ürün açıldı; ekledikten sonra kamerada duran aynı barkod yeniden açılmadı; başka barkod yeni ürünü getirdi; arka plana geçince ve ekrandan çıkınca kamera kapandı, dönünce açıldı.

**Proje klasörü taşındı (2026-12-26):** `C:\Users\Suayb\develop\katalog_siparis`. Eski yolda "Masaüstü" geçiyordu; Android derleme aracı Windows'ta ASCII dışı yolu reddediyor.

## Faz 8 — Çevrimdışı katalog ve sipariş kuyruğu (2026-12-27)

Görevler: [faz-8-plan.md](faz-8-plan.md). Kararlar: D-050, D-051. Yalnızca Android; web internet ister. Migration yok.

**Yapılanlar**
- Katalog, marka, kategori ve fiyatlar cihazdaki drift veritabanına iner; bağlantı hatasında oradan okunur. Bayi kendi fiyatını, Temsilci atanmış müşterilerinin fiyatlarını, Admin ve Personel yalnızca genel fiyatları görür.
- Çevrimdışı sipariş telefonda bekler, bağlantı gelince aynı idempotency anahtarıyla gider. Fiyat değiştiyse sipariş açılmaz; eski ve yeni toplam gösterilip onay istenir.
- Çevrimdışı şeridi, "Bekleyen siparişler" ekranı, menüde "Çevrimdışı veriyi güncelle" ve gönderilmemiş siparişle çıkış uyarısı.
- API: `GET /api/v1/offline/customer-prices` (yalnızca Satış Temsilcisi) ve sipariş isteğinde `expectedGrandTotal` (yalnızca karşılaştırılır).
- Deneme sırasında bulunup düzeltilen eski hata (Faz 5): sipariş listesindeki tarihler UTC işareti olmadan dönüyordu, telefon saati 3 saat geri gösteriyordu.

**Bitti tanımı**
- [x] İnternet yokken katalog açılıyor: emülatörde uçak modunda sıfırdan açılış, 30 ürün (Temsilci ve Bayi)
- [x] Sipariş kuyruğa alınıyor: `pending_orders_test`, `offline_order_flow_test`; emülatörde kapatıp açınca sipariş duruyor, bağlantı gelince sunucuda tek sipariş oluşuyor

**Güvenlik (Bölüm 8, bu fazın maddeleri)**
- [x] Yeni uç yalnızca temsilcinin kendi müşterilerini döner; 401, 403 ve başka temsilcinin müşterisi testli
- [x] Fiyat ve toplam istemciden alınmıyor; `expectedGrandTotal` yalnızca reddetmeye yarar
- [x] Sayfalama üst sınırı 20; token cihaz veritabanına yazılmıyor
- [x] KVKK: telefonda müşteriden yalnızca kod, unvan ve şehir; çıkışta silinir. Android yedeklemesi kapalı
- [x] `dotnet list package --vulnerable` temiz; yeni paketlerin lisansları MIT veya BSD

**Son doğrulama:** Flutter 597, backend 339 birim + 442 entegrasyon testi geçti; `flutter analyze` temiz; web yayın derlemesi, demo bilgisi denetimi ve debug APK derlemesi başarılı.

**Emülatörde denenenler (gerçek API, ayrı deneme veritabanı):** çevrimdışı arama, filtre, ayrıntı, elle barkod ve müşteri fiyatı; kuyruktayken fiyat değişimi (onaydan önce sipariş açılmadı); bekleyen siparişle çıkış (sonra giren bayi siparişi görmedi, temsilci dönünce gitti).

**Bilinen sınırlar**
- Gerçek telefonda ve zayıf sinyalde denenmedi.
- Gönderim yalnızca uygulama açıkken yapılır. Uygulama açılmadan kaybolan telefondaki veri uzaktan silinemez.
- Daha önce açılmamış görseller çevrimdışıyken yer tutucu görünür.

## Faz 9 — Raporlar ve grafikler (2026-12-29)
Plan: [faz-9-plan.md](faz-9-plan.md). Karar: D-052. Migration ve yeni paket yok. Faz 6, 7 ve 8'in elle denemeleri açıkken, kullanıcı onayıyla başlandı.

- API: `order-summary` yanıtında aylık toplamlar; yeni `GET /reports/customer-sales` ve `GET /reports/top-products`.
- Uygulama: Sipariş özetinde günlük/aylık grafik ve "Son 12 ay"; yeni "Müşteri satışları" ve "En çok satanlar" ekranları.

**Bitti tanımı**
- [x] Günlük/aylık sipariş, müşteri bazlı satış, en çok satanlar: `ReportsTests`, `SalesReportsTests`; üç raporun toplamları birbirini tutuyor (iptal hariç, silinmiş müşteri ve ürün dahil)
- [x] Yönetici panelinde grafikler: üç rapor ekranının widget testleri; yerleşim sahte veriyle görüntü alınarak bakıldı

**Güvenlik (Bölüm 8, bu fazın maddeleri)**
- [x] Uçlar yalnızca Admin ve Personele açık; Temsilci ve Bayi 403, girişsiz 401 (testli). Sorgu ayrıca `OrderAccess` ile daraltılıyor
- [x] `limit` en fazla 100, aralık en fazla 366 gün, `sort` iki sabit değer; ham SQL yok
- [x] KVKK: müşteriden yalnızca kod ve unvan döner (testli)

**Son doğrulama:** Flutter 652, backend 343 birim + 471 entegrasyon testi geçti; `flutter analyze` temiz; `dotnet list package --vulnerable` temiz.

**Bilinen sınırlar:** Chrome + gerçek API ile elle denenmedi. 100'den sonraki kayıtlar "Diğer" satırında toplanır. Raporlar çevrimdışı çalışmaz, Excel'e aktarılmaz.

## Faz 10 — Sağlamlaştırma (2026-12-29)
Plan: [faz-10-plan.md](faz-10-plan.md). Kararlar: D-053, D-054, D-055, D-056. Yeni migration: `CustomerAnonymizedAt`. Yeni paket yok. Faz 6-9'un elle denemeleri açıkken, kullanıcı onayıyla başlandı.

- Güvenlik denetimi ve kapatılan açıklar: [SECURITY.md](SECURITY.md). Barındırma ve yedekleme: [DEPLOYMENT.md](DEPLOYMENT.md). Telefona kurulum: [KURULUM.md](KURULUM.md).
- Excel indirme (ürün, fiyat listesi, sipariş, üç rapor, müşteri), Silinen müşteriler ekranı, `create-admin`, web'in API'den sunulması.

**Bitti tanımı**
- [x] Bölüm 8'deki 24 maddenin hepsi işaretli; her birinin kanıtı SECURITY.md'de

**Denenenler (ayrı LocalDB, gerçek API)**
- Chrome, release web: giriş, sayfa yenileme, iki sekme, çıkış, kullanıcı değişimi, ürün Excel'i; CSP hatası ve dış istek yok.
- Emülatör, deneme anahtarıyla imzalı release APK (R8): giriş, katalog, kamera açılışı, sunucu yokken açılış, sıraya giren siparişin gönderilmesi, sipariş Excel'i. `integration_test` geçti.
- Yedek alma ve geri yükleme betikleri; performans ölçümü (DEPLOYMENT.md).

**Son doğrulama:** Flutter 683, backend 343 birim + 521 entegrasyon testi geçti; `flutter analyze` ve `dotnet build` temiz; `dotnet list package --vulnerable` temiz.

**Denenmeyenler:** CI'ın yeni adımları (push yapılmadı), gerçek telefon, gerçek imza anahtarı, canlı sunucu ve tünel. Emülatör kamerasında gerçek barkod okutulmadı. "Anonimleştir" gerçek API'ye karşı ekrandan denenmedi; uç ve ekran ayrı ayrı testli.

## Faz 11 — Yönetici izniyle müdahale (2027-01-01)
Plan: [faz-11-plan.md](faz-11-plan.md). Karar: D-057. Yeni migration: `OrderStatusPermission`. Yeni paket yok. Faz 6-10'un elle denemeleri açıkken, kullanıcı onayıyla başlandı.

- Admin, kullanıcı ekranından Personel veya Satış Temsilcisine "Sipariş durumunu değiştirebilir" izni verir ve geri alır.
- İzinsiz kullanıcı yalnızca kendi girdiği siparişi onaydan önce iptal eder. İzinle yapılan geçişte izni veren geçmişe yazılır; bayi bu adı görmez.
- **Herkes izinsiz başlar:** güncellemeden sonra Personele izin verilmezse siparişleri yalnızca Admin ilerletir.

**Bitti tanımı** (`OrderStatusTests`, `UsersTests`)
- [x] İzinsiz müdahale reddediliyor: `Without_permission_someone_elses_order_cannot_be_changed`; geri alınan izin aynı token'la biter: `Revoked_permission_stops_the_same_token_and_keeps_old_history`
- [x] İzinli müdahale ve izni veren geçmişe yazılıyor: `Permitted_staff_runs_the_whole_flow_and_every_entry_names_changer_and_authorizer`

**Güvenlik (Bölüm 8, bu fazın maddeleri)**
- [x] İzin görünürlüğü genişletmez: izinli Temsilci başkasının müşterisinde 404 alır
- [x] İzin veren ve tarih istemciden alınmaz; diğer roller kendine izin veremez (403); Admin ve Bayi'ye izin 400
- [x] Denetim kaydında ad ve e-posta yok

**Son doğrulama:** Flutter 731 (D-058 ile), backend 362 birim + 558 entegrasyon testi geçti; `flutter analyze` ve `dotnet build` temiz; `dotnet list package --vulnerable` temiz.

**CI:** üç iş de yeşil; Android release derlemesi Java 21 ister.

**Bilinen sınırlar:** Chrome + gerçek API ile elle denenmedi. İzni veren Admin pasife alınırsa izin sürer. `SUAYB`'a `CustomerAnonymizedAt` ve `OrderStatusPermission` migration'ları **yedek alınmadan** uygulandı; ikisi de yalnızca boş sütun, indeks ve kısıt ekler, kayıtlar yerinde.

## Sıradaki adım
1. **İlk gerçek müşteri veya siparişten önce yedeklemeyi kur** (`backend/scripts/backup.ps1`). Şu an yalnızca örnek veri var; yedek gerekmiyor (kullanıcı kararı, 2027-01-01).
2. **İmza anahtarını oluştur ve yedekle**, APK'yı telefona kur ([KURULUM.md](KURULUM.md)). Eski uygulamanın bekleyen siparişlerini gönder, sonra onu kaldır.
3. **Faz 7'yi bitir, Faz 8'i dene (telefonda):** gerçek ürünlerle okuma (küçük ve kıvrımlı etiketler dahil), fener, art arda üç ürün; uçak modunda katalog ve sipariş, zayıf sinyalde gönderim, tek sipariş.
4. **Faz 6'yı elle dene (Chrome + API, Admin):** marka → ürün → görsel → 3 doğru, 2 hatalı satırlı Excel → raporu düzeltip yeniden yükle. Fiyat Excel'ini bir listeye yükle. Bayi kullanıcısı ekle ve onunla gir. Personel bu ekranları açamamalı.
5. **Faz 5B, 9 ve 10'u elle dene:** bayi siparişi ve iptali; üç rapor ve Excel'leri; deneme müşterisini silip anonimleştir.
6. **Faz 11'i elle dene:** Personelde düğme yok → Admin izni açar → Personel onaylar → geçmişte izni veren görünür → bayi görmez → izin kapanınca deneme reddedilir.
7. Açık sorular korunur: stok, minimum sipariş, bildirim.
