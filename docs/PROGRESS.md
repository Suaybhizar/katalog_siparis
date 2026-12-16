# İlerleme

Her oturumun sonunda güncellenir. Kurallar ve faz tanımları: [CLAUDE.md](../CLAUDE.md) §6.
Kararlar ve gerekçeleri: [DECISIONS.md](DECISIONS.md).

**Son güncelleme:** 2026-12-16 · **Şu anki faz:** 1 tamamlandı, Faz 2 öncesi düzeltmeler yapıldı → sıradaki **Faz 2**

## Faz durumu

| Faz | İçerik | Durum |
|---|---|---|
| 0 | Hazırlık, durum raporu, belgeler | ✅ Tamamlandı (2026-12-16) |
| 1 | Backend iskeleti, DbContext, migration, seed, `/health` | ✅ Tamamlandı (2026-12-16) |
| 2 | Kimlik doğrulama, JWT + refresh token, roller | ⏳ Sıradaki |
| 3 | Katalog API'den (arama, filtre, sayfalama, görseller) | 🟡 Flutter tarafı fake veriyle hazır |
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

## Açık sorular (ilgili fazda sorulacak)
- Stok takibi yapılacak mı? Stok yoksa sipariş engellenecek mi? (Faz 5)
- Minimum sipariş tutarı veya koli zorunluluğu? (Faz 5)
- İskonto satır bazında mı, sipariş bazında mı? (Faz 4)
- Bayiler kendileri mi sipariş verecek? (Faz 2)
- Sipariş bildirimi e-posta/WhatsApp ile olacak mı? (Faz 5)
- Mevcut ürün listesinin Excel sütunları? (Faz 6)

## Sıradaki adım
**Faz 2:** Kimlik doğrulama: giriş, JWT (15 dk) + rotasyonlu refresh token, roller ve politikalar, hesap kilitleme, giriş endpoint'inde rate limiting; Flutter giriş ekranı, `flutter_secure_storage`, Dio interceptor, go_router koruması. Başlamadan önce sorulacak: bayiler kendileri mi sipariş verecek?
