# Faz 10 planı: Sağlamlaştırma, güvenlik denetimi, Android release, Excel indirme

**Tarih:** 2026-12-29 · Onaylandı. Biten görevin satırına ✅ konur.

## Context
Faz 0-9'un özellikleri hazır, ama uygulama canlıya çıkmaya hazır değil. Bu faz Bölüm 8'i baştan denetler, bulunan boşlukları testle kapatır, imzalı Android paketini ve canlı ortam hazırlığını yapar, README ile CV metnini yazar.

**Bitti tanımı:** Bölüm 8'deki tüm maddeler işaretli.

**Çelişki:** `docs/PROGRESS.md` Faz 10'u elle denemelerden sonraya koyuyor. Faz 6, 7, 8 ve 9'un elle denemeleri açık. Bu planı onaylamak, onlar açıkken başlamak demektir; Faz 7 "tamamlandı" yazılmaz.

### Kullanıcı kararları (2026-12-29)
- Uygulama kimliği `com.suaybhizar.katalogsiparis`, görünen ad "Katalog Sipariş".
- Canlı ortam: hazırlık ve ücretsiz seçeneklerin karşılaştırması. Kurulum yok.
- KVKK: silinmiş müşteride ayrı "Anonimleştir" işlemi, yalnızca Admin.
- Web'de yenileme anahtarı HttpOnly çerezde (D-026 web için değişir).
- **Google Play'de yayın yok.** Uygulama kullanıcının kendi cihazlarına ve isteyen müşteriye elden kurulur.
- **Excel indirme bu faza eklendi:** ürün ve fiyat listeleri, raporlar, siparişler, müşteri listesi. (Faz 9'daki "Excel indirme yok" kararının yerine.)

### Planlama sırasında bulunan boşluklar
| Boşluk | Görev |
|---|---|
| Üretimde ilk yönetici oluşturulamıyor: seed yalnızca geliştirmede, kullanıcıyı yalnızca Admin ekliyor | 4 |
| Benzersiz indeks hatası istisnayla loglanıyor; SQL Server mesajı çakışan değeri (ör. e-posta) içerir | 2 |
| Silinen müşterinin kişisel verisi kalıcı; eski denetim kayıtlarında unvan ve şehir de var | 5 |
| Proxy arkasında gerçek IP okunmuyor; `AllowedHosts` `*`; giriş ve yenileme dışında istek sınırı yok | 3 |
| Release debug anahtarıyla imzalanıyor, R8 ayarı açıkça yazılı değil; API adresi verilmezse `localhost` ile derleniyor | 8 |
| `web/manifest.json` ve `index.html` şablon metinleri taşıyor | 8 |

Geçmiş taraması depoda gizli değer göstermedi; tek şifre CI'daki geçici test veritabanına ait. Görev 1'de yeniden doğrulanır.

## Tasarım

### Web oturumu (HttpOnly çerez)
- İstemci `X-Session-Mode: cookie` başlığı gönderirse `/auth/login` ve `/auth/refresh` yenileme anahtarını yalnızca çereze yazar; JSON'da alan gelmez. Android akışı değişmez.
- Çerez: `HttpOnly`, `Secure`, `Path=/api/v1/auth`, `SameSite=Strict`. Geliştirmede web `http://localhost`, API `https://localhost` olduğundan tarayıcı bunları ayrı site sayar; yalnızca Development ayarında `SameSite=None`.
- **CSRF:** çerezle gelen istekte özel başlık zorunlu ve `Origin` izinli listede (veya API'nin kendi adresi) olmalı. Diğer uçlar Bearer istediği için çerez onlarda işe yaramaz. CORS'a `AllowCredentials` eklenir, izinli adres listesi aynı kalır.
- Yenileme 401 dönünce çerez **silinmez**: başka sekme az önce yenilemiş olabilir. İstemci kısa bekleyip bir kez daha dener (D-029'un 30 sn toleransı korunur). Çıkış çerezi siler.
- Flutter web: access token yalnızca bellekte. Açılışta sessiz yenileme yapılır; 401 → giriş ekranı, bağlantı hatası → açılış ekranında "Yeniden dene". Eski `auth_session` kaydı silinir, web kullanıcıları bir kez yeniden giriş yapar.
- Platform farkı `AuthController` içine dağılmaz: `domain/`'de oturum saklama arayüzü, Android ve web için iki uygulama.
- Başka sekmede farklı kullanıcı giriş yaptıysa yenileme onun oturumunu getirir; sepet ve sağlayıcılar yeni kullanıcıya göre sıfırlanır (testli).

### Web'i API'den sunma (isteğe bağlı)
`Web:RootPath` doluysa API, `build/web` klasörünü aynı adresten sunar. Çerez için web ve API aynı sitede olmalı; ücretsiz barındırmaların ortak alan adlarında bu sağlanmaz. Web sayfaları kendi CSP'sini alır (`script-src 'self' 'wasm-unsafe-eval'`, `frame-ancestors 'none'`), API yanıtlarının sıkı CSP'si aynı kalır. Derleme: `flutter build web --release --csp --no-web-resources-cdn`. Adresler `#` ile çalıştığından sunucuda yönlendirme kuralı gerekmez.

### Üretim ayarları
- `ForwardedHeaders` yalnızca ayarda yazılı proxy adreslerinden kabul edilir; boşsa kapalıdır. Ara katmanların en başında çalışır.
- Genel istek sınırı: kullanıcı (yoksa IP) başına dakikada 600, ayarlanabilir.
- Production'da `AllowedHosts` `*` veya `Images:PublicBaseUrl` boşsa uygulama açılmaz (`JwtOptions` doğrulama deseni).
- `create-admin` komutu: e-posta ve ad argümanla, şifre gizli girişle alınır; aktif Admin varsa reddeder. Kurallar `UserService` doğrulayıcısından gelir, işlem denetim kaydına yazılır.
- Girişte kullanıcının 30 günden eski, süresi dolmuş yenileme kayıtları silinir.

### Anonimleştirme
- `Customer.AnonymizedAt` (yeni migration). `GET /customers/deleted` ve `POST /customers/{id}/anonymize`; yalnızca Admin, RowVersion denetimli. Silinmemiş müşteri 409.
- Tek işlemde: unvan "Anonim müşteri #id", kod `ANON-{id}`; vergi, telefon, e-posta, adres ve şehir boş; temsilci bağı kalkar. Kod değiştiği için aynı kodla açılan yeni müşteri eski siparişlere bağlanmaz (D-024'ün geri getirmesi devreye girmez).
- Bağlı pasif bayi kullanıcısının adı ve e-postası değiştirilir, şifresi geçersiz kılınır, oturum kayıtları silinir.
- Müşterinin eski denetim kayıtlarındaki değerler temizlenir; kim, ne zaman, hangi işlem bilgisi kalır.
- Sipariş tutarları ve raporlar değişmez. Sipariş notlarındaki serbest metin ve eski yedekler kapsam dışıdır; ekrandaki uyarıda ve SECURITY.md'de yazılır.
- Ekran: Yönetim → Müşteriler'de "Silinenler" görünümü, geri alınamaz uyarılı onay. Barkod gibi serbest giriş yok.

### Android release
- Yeni kimlik; `MainActivity` paketi taşınır. Telefondaki eski uygulama ayrı uygulama sayılır: önce bekleyen siparişler gönderilmeli, sonra eskisi kaldırılmalı.
- İmza `android/key.properties`'ten okunur (`.gitignore`'da). Dosya yoksa paket **imzasız** kalır, debug anahtarına düşmez. Anahtarı ve şifreyi kullanıcı kendi oluşturur; komutu ben veririm, şifreyi görmem.
- `isMinifyEnabled` ve `isShrinkResources` açık yazılır; gerekirse barkod motoru için ProGuard kuralı.
- `ensureSafeConfig` genişler: release'te `API_BASE_URL` açıkça verilmeli ve `https` olmalı; `http` yalnızca `localhost`, `127.0.0.1` ve `10.0.2.2` için.
- **Elden kurulum:** dağıtılan dosya imzalı APK'dır. Güncelleme aynı imza anahtarı ve artan sürüm numarası ister; otomatik güncelleme yoktur. Kurulum, güncelleme ve kaldırma adımları `docs/KURULUM.md`'de.
- "Porselen ve erik" renklerinde uygulama ikonu ve açılış ekranı; web ikonları ve metinleri de güncellenir. Yeni paket yok.

### Excel indirme (`/api/v1/exports/...`)
| Dosya | Kim | İçerik |
|---|---|---|
| Ürünler | Admin | İçe aktarma şablonuyla aynı sütunlar; düzeltilip geri yüklenebilir |
| Fiyat listesi | Admin | Seçilen liste, fiyat şablonuyla aynı sütunlar; geri yüklenebilir |
| Raporlar (üç adet) | Admin, Personel | Ekrandaki tarih aralığı ve sıralama; `ReportService` ile aynı hesap |
| Siparişler | Giriş yapan herkes | Tarih aralığı (en fazla 366 gün); "Siparişler" ve "Satırlar" sayfaları; yalnızca görülebilen siparişler (`OrderAccess.Scope`) |
| Müşteriler | Admin | Kişisel veri içerir; her indirme denetim kaydına yazılır, değerler yazılmaz |

- Rapor ve siparişte tutar ve adet gerçek sayı hücresidir, Excel'de toplanabilir. Barkod, kod, vergi no ve telefon metindir. Metin hücresi formüle dönüşmez (D-047).
- Satır üst sınırı var. Aşılırsa dosya eksik inmez, "aralığı daraltın" hatası döner.
- Var olan `IExcelWriter`, şablon sütunları (`ImportColumns.cs`) ve istemcideki `excel_files.dart` kullanılır. Yeni paket yok.

## Görevler

| # | Görev | Katman | Dosyalar | Kim yapar | Bağımlı | Doğrulama |
|---|---|---|---|---|---|---|
| 1 ✅ | Bölüm 8 denetimi: her madde için kanıt (dosya, test) veya açık; uç × rol tablosu | docs | `docs/SECURITY.md` (taslak) | Ana | - | Kanıtsız madde "açık" yazılır |
| 2 ✅ | Log düzeltmesi: istisna mesajındaki kişisel veri loglanmaz (EF'in kendi kaydı dahil) | Api | `GlobalExceptionHandler.cs`, `appsettings.json` | Ana | 1 | Önce hatayı yakalayan test: çakışan e-posta logda yok |
| 3 ✅ | Proxy, genel istek sınırı, üretim ayar doğrulaması | Api | `Program.cs`, `Auth/RateLimits.cs` | Ana | 1 | Sahte `X-Forwarded-For` yok sayılır; sınırda 429; eksik ayarla açılmaz |
| 4 ✅ | `create-admin` ve eski yenileme kayıtlarının temizliği | Application, Api | `Program.cs`, `Users/`, `Auth/AuthService.cs` | Ana | 3 | Boş veritabanında açılır, ikinci kez reddeder |
| 5 ✅ | Anonimleştirme kuralı ve migration | Domain, Application, Infrastructure | `Customer.cs`, yeni `CustomerAnonymizer.cs` | Ana | 1 | Hiçbir tabloda eski değer kalmaz; rapor toplamı aynı |
| 6 ✅ | Anonimleştirme uçları ve testleri | Api, test | `CustomersController.cs`, `CustomersTests.cs` | backend-yazici | 5 | 200, 401, 403, 404, 409 |
| 7 ✅ | Çerez oturumu (API ve Flutter), API'den web sunumu ve CSP | Api, auth | `AuthController.cs`, yeni `Auth/RefreshCookie.cs`, `SecurityHeadersMiddleware.cs`, `lib/features/auth/`, `token_storage.dart` | Ana | 3 | Aşağıdaki çerez testleri |
| 8 ✅ | Android kimliği, imza, R8, ikon, açılış ekranı, web metinleri, `ensureSafeConfig` | android, web, core | `build.gradle.kts`, `AndroidManifest.xml`, `web/`, `env.dart` | Ana | 7 | İmzalı APK emülatörde açılır |
| 9 ✅ | "Silinenler" ve "Anonimleştir" ekranı | customers | `presentation/admin/`, `data/`, `application/` | Ana + /yeni-ozellik | 6 | Sahte ve gerçek repository testi |
| 10 ✅ | Widget testleri | test | `test/features/customers/`, `test/features/auth/` | test-yazici | 7, 9 | 400 ve 1280 px, yazı ölçeği 2.0 |
| 10a ✅ | Excel sayı hücresi desteği, indirme servisi ve yetki kuralları | Application, Infrastructure | `IExcelWriter.cs`, `ClosedXmlExcelWriter.cs`, yeni `DataExport/` | Ana | 5 | İndirilen ürün ve fiyat dosyası değişmeden geri yüklenir; rapor toplamı ekranla aynı |
| 10b ✅ | İndirme uçları ve testleri | Api, test | yeni `ExportsController.cs`, `ExportTests.cs` | backend-yazici | 10a | 200, 400, 401, 403, 404; bayi ve temsilci başkasının siparişini indiremez |
| 10c ✅ | Ekranlarda "Excel indir" düğmeleri (web ve Android) ve testleri | catalog, pricing, reports, orders, customers | ilgili ekranlar, `excel_files.dart` | Ana, test-yazici | 10b | Kilitli düğme, hata mesajı, sahte modda çalışma |
| 11 ✅ | Performans: ayrı LocalDB'de 5.000 ürün, 20.000 sipariş | test, Application | yeni sorgu sayısı testi | Ana | 6 | Sorgu sayısı kayıtla artmaz; süreler yazılır, yavaş sorgu düzeltilir |
| 12 ✅ | Yedekleme ve geri yükleme denemesi | betik | `backend/scripts/` | Ana | 5 | LocalDB'de yedek al, ayrı adla geri yükle, sayıları karşılaştır |
| 13 ✅ | CI: imzasız release APK, demo bilgisi ve izin denetimi, CSP'li web derlemesi | CI | `.github/workflows/ci.yml` | Ana | 8 | Push sonrası üç iş yeşil |
| 14 ✅ | Barındırma karşılaştırması, sunucu kurulum adımları, telefona elden kurulum | docs | `docs/DEPLOYMENT.md`, `docs/KURULUM.md` | Ana | 7, 12 | Ücret ve sınırlar resmi sayfadan, tarihli |
| 15 ✅ | Kapanış: SECURITY.md, D-053 ve sonrası, README, CHANGELOG, `docs/CV.md`, PROGRESS | docs | `docs/`, `README.md`, `CLAUDE.md` | analiz-duzeltici, Ana | hepsi | Kapanış listesi |

Görevler tek tek yapılır. Her birinin sonunda commit mesajı önerilir; onaysız commit ve push yapılmaz.

## Doğrulama
- **Çerez testleri (API):** JSON'da yenileme anahtarı yok; çerez bayrakları doğru; başlıksız ve yabancı `Origin`'li istek reddedilir; çıkıştan sonra yenileme 401; başlıksız Android akışının mevcut testleri değişmeden geçer.
- **Çerez testleri (Flutter):** açılışta geri yükleme, 401, bağlantı hatası, iki sekme yarışı, kullanıcı değişimi; web'de depoya token yazılmaz.
- **Chrome + gerçek API:** giriş, sayfayı yenileme, iki sekme, çıkış; API'den sunulan release web'de konsolda CSP hatası yok, görseller ve barkod girişi çalışıyor.
- **Emülatör, release APK:** giriş, katalog, barkod okuma, çevrimdışı açılış ve sipariş (R8'in bozabileceği yerler). `integration_test` bir kez çalıştırılır.
- **Her backend görevinde:** `dotnet build`, `dotnet test`. **Kapanışta:** `/kontrol`, `dotnet list package --vulnerable --include-transitive`, `flutter pub outdated`.
- Migration geliştirme veritabanına API açılınca uygulanır; öncesinde `SUAYB` için yedek almanı önereceğim. Testler yalnızca LocalDB'de çalışır.

## Bitti tanımının kanıtı
`docs/SECURITY.md`'de Bölüm 8'in her maddesi için durum, kanıt (test veya komut çıktısı) ve kalan risk yazılır. CLAUDE.md'deki kutular ancak kanıt varsa işaretlenir.

| Bölüm 8 grubu | Bu fazdaki iş |
|---|---|
| Kimlik ve yetki | Denetim; nesne bazlı yetki testlerinin eksikleri; web çerezi |
| Veri ve girdi | Denetim; üst sınırlar ve dosya yükleme kanıtı |
| Altyapı | Görev 2, 3, 7: loglar, proxy, istek sınırı, CSP, üretim ayarları |
| İstemci | Görev 7, 8: token saklama, R8, imza anahtarı repoda değil |
| Bağımlılıklar | İki komutun çıktısı; ana sürüm yükseltmesi yapılmaz, listelenir |
| KVKK | Görev 2, 5, 6, 9; müşteri Excel'i yalnızca Admin ve denetim kayıtlı (10a, 10b) |

**Kabul edilen risk olarak yazılacak:** pasife alınan kullanıcının access token'ı en fazla 15 dakika daha geçerli kalır. Kapatmak her istekte veritabanı sorgusu ister.

## Senden gerekecekler
- İmza anahtarını oluşturmak ve **yedeklemek** (görev 8). Anahtar kaybolursa kurulu uygulamalar güncellenemez; kaldırılıp yeniden kurulmaları gerekir.
- Commit ve push onayları; Faz 6-9 elle denemeleri.

## Kapsam dışı
Gerçek sunucu kurulumu, Google Play yayını (yapılmayacak), ana paket sürümü yükseltmeleri, Faz 11.
