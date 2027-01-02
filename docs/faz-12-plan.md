# Faz 12 planı: Uygulama içi güncelleme ve uluslararası standartlara uyum

> Onaydan sonra ilk iş: bu dosya `docs/faz-12-plan.md` olarak kaydedilir (komutun ürettiği uzun ad yerine). Biten göreve ✅ konur.

## Onaydan sonra gelen değişiklik (2027-01-02)
Kullanıcı proje bitince repoyu **private** yapacak. Private repodaki Release girişsiz indirilemez; uygulamaya GitHub anahtarı gömülmez. Bu yüzden:
- APK ve `update.json`, yalnızca bunları içeren ayrı ve herkese açık `katalog-siparis-surumler` reposunda yayınlanır. CI oraya yalnızca o repoya yazabilen bir anahtarla (`RELEASES_TOKEN`) yükler. Repoyu ve anahtarı kullanıcı kurar.
- Private repoda ücretli olan özellikler zorunlu tutulmaz: CodeQL yalnızca repo herkese açıkken çalışır, derleme kanıtı (attestation) ve GitHub "environment" kullanılmaz.

> **Uygulanırken değişenler:** Kullanıcı kod deposunu gizli yapacağı için APK ayrı ve açık `katalog-siparis-surumler` deposunda yayınlanır (D-059); derleme kaynağı kanıtı (attestation) bu yüzden eklenmedi. `app-login.sql` yerine `app-login.ps1` yazıldı. Alt ajan kullanılmadı.

## Context
- **İstek:** GitHub'a yeni kod gidince kullanıcı uygulamada "Uygulama güncelle → Güncellemeleri kontrol et" ile güncellesin. Ardından kodun tamamı uluslararası standartlara göre incelensin, açıklar kapatılsın, testler geçsin, commit'ler sorulmadan atılsın.
- **Bugün:** APK elden kuruluyor (D-056). GitHub'da hiç Release yok, imza anahtarı henüz üretilmemiş, canlı sunucu yok. Repo herkese açık; uygulama Release dosyasını şifresiz indirebilir.
- **Ölçüt:** OWASP ASVS 5.0 (Seviye 1 tam; Seviye 2'den uygulananlar ve açık kalanlar yazılı), OWASP API Top 10, OWASP MASVS (Android), NIST SSDF (geliştirme süreci). Bu bir iç incelemedir; sertifika veya bağımsız sızma testi yerine geçmez.

### Bu planı onaylarken kabul edilen kararlar
1. **İmza anahtarı GitHub'da şifreli "secret" olarak durur** (D-056 değişir). Otomatik yayın bunu gerektirir. Anahtarı ve şifreyi kullanıcı kendi bilgisayarında betikle üretir; ben görmem.
2. **Yeni sürüm, `pubspec.yaml` sürümü artırılıp `main`'e gönderilince çıkar.** Yalnızca belge veya yarım iş gönderilince kullanıcılara güncelleme gitmez.
3. **Faz sonunda `main`'e `git push` yapılır** (CI ancak öyle çalışır). GitHub depo ayarlarına dokunulmaz.
4. Faz 6-11'in elle denemeleri açıkken Faz 12'ye başlanır (CLAUDE.md §6 ile çelişki).

### Kapsam dışı
- Sunucunun kendini güncellemesi: düğme yalnızca uygulamayı günceller. Sunucu `docs/DEPLOYMENT.md` adımlarıyla güncellenir ve **uygulamadan önce** güncellenmelidir.
- İki adımlı giriş (MFA): ASVS Seviye 2 ister, ayrı bir faz büyüklüğündedir. `docs/SECURITY.md`'ye açık madde olarak yazılır.
- Ana sürüm paket yükseltmeleri (riverpod 3, go_router 18).

## A. Uygulama içi güncelleme

**Yayın:** `.github/workflows/ci.yml` içine `release` işi. Üç mevcut iş geçince, yalnızca `main`'e push'ta çalışır.
- `v<sürüm>` etiketi varsa atlar. Secret veya `API_BASE_URL` değişkeni yoksa açık bir notla atlar; CI kırılmaz.
- İmzalı APK derler, imzayı `apksigner` ile doğrular, `check_release_bundle.dart` çalıştırır.
- GitHub Release açar: `katalog-siparis.apk` ve `update.json` (sürüm, build numarası, SHA-256, boyut, CHANGELOG notları) + derleme kaynağı kanıtı (attestation).
- Yazma izni yalnızca bu işte.

**İstemci:** yeni `lib/features/app_update/` (domain / data / application / presentation), Fake + gerçek depo.
- Hesap menüsünde (`account_menu.dart`) "Uygulama güncelle"; giriş ekranında sürüm yazısı da aynı `/update` ekranını açar. Bütün roller görür.
- Ekran: kurulu sürüm, "Güncellemeleri kontrol et", yenilikler, ilerleme çubuğu, iptal, hata ve yeniden deneme.
- **Android:** dosya uygulamanın özel önbelleğine iner. Kurulum ekranı ancak şunlar tutarsa açılır: boyut ve SHA-256, paket adı, daha büyük build numarası, **kurulu uygulamayla aynı imza**. İndirme adresi kodda sabittir, `update.json`'dan okunmaz. Oturum belirteci GitHub'a gönderilmez (ayrı Dio).
- Yerel kod: `MainActivity.kt` yanında yeni kanal (mevcut `platform_settings.dart` deseni), kendi FileProvider'ı, `REQUEST_INSTALL_PACKAGES` izni. Son onayı Android kullanıcıya sorar; sessiz kurulum yapılamaz.
- **Web:** sunucudaki `version.json` karşılaştırılır, yeniyse "Yenile" görünür.
- Sürüm: `lib/core/config/app_version.dart`; `pubspec.yaml` ile eşitliği testle korunur. `tool/bump_version.dart` ikisini birlikte artırır.
- Bekleyen siparişler ve oturum güncellemede kalır. SHA-256 için `crypto` paketi (dart.dev, BSD, ücretsiz).

**Anahtar kurulumu:** `tool/setup_release_signing.ps1` anahtarı proje dışında üretir, şifreyi gizli sorar, secret'ları `gh` ile yükler.

## B. Şimdiden bulunan güvenlik açıkları

**SQL enjeksiyonu: bulunmadı.** `backend/src` içinde ham SQL yok; aramalar parametreli ve LIKE karakterleri kaçışlı. Bunu kalıcı kılmak için ham SQL kullanımını yakalayan bir test eklenir.

| # | Bulgu | Düzeltme |
|---|---|---|
| B1 | Pasif yapılan, şifresi sıfırlanan veya çıkış yapan kullanıcının erişim belirteci 15 dk daha geçerli | `RefreshTokens.SessionId`; JWT'ye `sid`. Her istekte oturumun açık, kullanıcının aktif, rol ve müşterinin aynı olduğu tek sorguyla bakılır. Yenileme tek işlemde yapılır |
| B2 | Oturum sürekli yenilenerek sonsuza kadar açık kalabiliyor | `SessionStartedAt`; en fazla 30 gün, sonra yeniden giriş |
| B3 | Kullanıcı kendi şifresini değiştiremiyor; şifreyi yönetici biliyor | `POST /auth/password` (mevcut şifre ister, diğer oturumları kapatır) + "Şifre değiştir" ekranı |
| B4 | "Harf + rakam" yeterli; `password123` kabul ediliyor | En az 10 karakter kalır; yaygın şifre listesi (MIT) ve e-posta/firma adı reddedilir, harf-rakam zorunluluğu kalkar |
| B5 | Şifre hash'i varsayılan tur sayısında (güncel OWASP değerinin altında) | Değer resmi OWASP sayfasından doğrulanıp ayarlanır; eski hash'ler girişte kendiliğinden yenilenir |
| B6 | Geliştirme sunucusunun adı ve bağlantı dizesi `appsettings.json`'da; üretimde ayar unutulursa ona düşer | `appsettings.Development.json`'a taşınır; üretimde boşsa uygulama açılmaz |
| B7 | Üretimde veritabanı şifrelemesi ve sertifika denetimi zorunlu değil | `ProductionChecks`: `Encrypt` kapalıysa veya uzak sunucuda `TrustServerCertificate=True` ise açılmaz |
| B8 | API için ayrı, düşük yetkili veritabanı hesabı tanımlı değil | `backend/scripts/app-login.sql`: yalnızca okuma/yazma; migration ayrı yetkiyle |
| B9 | CI eylemleri sürüm etiketiyle; `permissions` yok; kod taraması yok | Eylemler commit SHA'sına sabitlenir, varsayılan `contents: read`, CodeQL, Dependabot |
| B10 | `Server` başlığı, eksik `Permissions-Policy`/COOP/CORP, bilinmeyen e-postayla giriş denemesi loglanmıyor | Başlıklar tamamlanır; deneme e-posta yazılmadan IP ile loglanır |

B1 ve B2 tek migration'dır (`RefreshTokenSession`, yalnızca sütun ve indeks ekler). Geçişte herkesin belirteci bir kez kendiliğinden yenilenir.

## C. Kodun tek tek incelenmesi
Üretilen dosyalar hariç bütün kaynak dosyalar bölüm bölüm okunur: Domain → Application → Infrastructure → Api → betikler → Flutter core → her özellik → Android/web → testler.
- **Bakılanlar:** yetki ve nesne kapsamı, girdi doğrulama, yarış durumu, hata yönetimi, kişisel veri, para hesabı, kaynak kapatma, tekrar, adlandırma, katman ihlali, erişilebilirlik. Görsellerde kalan konum (EXIF) bilgisi de burada doğrulanır.
- **Kayıt:** `docs/faz-12-inceleme.md`: bölüm, okunan dosyalar, bulgu, önem, sonuç. Hatalarda önce yakalayan test yazılır.
- **Otomatik kurallar:** Dart `strict-casts`, `strict-inference`, `strict-raw-types`; .NET güvenlik analizörleri; `.editorconfig`; CI'da biçim denetimi ve kapsam raporu.
- **Süreç belgeleri:** kökte `SECURITY.md` (açık bildirimi), `CONTRIBUTING.md`, PR şablonu. Çalışan davranış gereksiz yere yeniden yazılmaz.

## Görevler

| # | Görev | Katman | Dosyalar | Kim yapar | Bağımlı | Doğrulama |
|---|---|---|---|---|---|---|
| 1 ✅ | Plan, faz satırı, temel test koşusu | Belge | `docs/`, `CLAUDE.md` | Ana oturum | – | Mevcut testler yeşil |
| 2 ✅ | Oturum modeli ve migration (B1, B2) | Domain, Infra, App | `RefreshToken`, `AuthService`, `AuthenticationSetup`, `JwtTokenService` | Ana oturum | 1 | Pasif/çıkış/sıfırlama sonrası anında 401; 30 gün sınırı; eşzamanlı yenileme |
| 3 ✅ | Şifre kuralları, hash, kendi şifresini değiştirme (B3-B5) | App, Api | `UserModels`, `PasswordHasherAdapter`, `AuthController` | Ana oturum | 2 | 200/400/401/429 testleri, eski hash yenilenir |
| 4 ✅ | Bağlantı ve başlıklar (B6-B8, B10), ham SQL testi | Api, betik | `ProductionChecks`, `Program.cs`, `appsettings*.json` | Ana oturum | 1 | `HostingTests`, `StartupTests` |
| 5 ✅ | Backend incelemesi | Backend | `backend/` | Ana oturum; rutin düzeltme `backend-yazici` | 2-4 | `dotnet build`, `dotnet test` |
| 6 ✅ | Şifre değiştirme ekranı | Flutter | `features/auth` | Ana oturum | 3 | Widget testi |
| 7 ✅ | Güncelleme özelliği (Dart) | Flutter | `features/app_update`, router, menü | Ana oturum + `/yeni-ozellik` | 1 | Sürüm karşılaştırma, bozuk SHA, iptal, bağlantı hatası testleri |
| 8 ✅ | Android kurulum kodu | Android | `MainActivity.kt`, manifest | Ana oturum | 7 | Emülatörde deneme |
| 9 ✅ | Ekran testleri | Flutter | `test/features/` | `test-yazici` | 6, 7 | `flutter test` |
| 10 ✅ | Flutter incelemesi, sıkı analiz | Flutter | `lib/`, `web/` | Ana oturum; lint `analiz-duzeltici` | 6-9 | `flutter analyze` temiz |
| 11 ✅ | Yayın işi, CI sertleştirme (B9), imza betiği | CI | `.github/`, `tool/` | Ana oturum | 8 | Gerçek CI koşusu |
| 12 ✅ | Belgeler, 0.12.0 sürümü, push | Belge | Aşağıda | Ana oturum | Hepsi | CI yeşil |

Her görev sonunda Türkçe commit atılır. Aynı dosyalarda iki ajan birlikte çalışmaz.
Güncellenecek belgeler: `PROGRESS`, `DECISIONS` (D-059 güncelleme ve imza, D-060 oturum, D-061 şifre), `SECURITY` (ASVS eşlemesi), `KURULUM`, `DEPLOYMENT`, `CHANGELOG`, README, `CLAUDE.md` §5, §6, §8.

## Bitti tanımı ve kanıtı
- **Güncelleme çalışıyor:** emülatörde geçici test anahtarıyla eski sürüm → yeni sürüm kurulur; oturum ve bekleyen sipariş durur. Farklı imzalı, bozuk ve eski APK reddedilir.
- **Bulgular kapandı:** B1-B10'un her biri testle veya CI koşusuyla kanıtlı; inceleme tablosunda açık kritik/yüksek bulgu yok.
- **Testler:** `flutter analyze`, `flutter test`, `dotnet build`, `dotnet test`, `dotnet list package --vulnerable`, release APK ve web derlemesi, GitHub CI yeşil. Test silinmez veya zayıflatılmaz; davranışı bilerek değişen test gerekçesiyle güncellenir.
- **İlgili §8 maddeleri:** kimlik ve yetkinin tamamı, ham SQL, gizli anahtar, HTTPS/başlıklar, log, istemci ve bağımlılık maddeleri yeniden denetlenir.

## Senden gerekenler (yazılım bitince, gerçek güncelleme için)
1. `tool/setup_release_signing.ps1` çalıştırıp anahtarı iki yerde yedeklemek.
2. Sunucuyu kurup adresini GitHub'da `API_BASE_URL` değişkenine yazmak. **Bu ikisi olmadan Release çıkmaz.**
3. Güncelleme düğmesini içeren ilk APK'yı elden kurmak; eski sürümlerde bu düğme yok. Farklı anahtarla imzalı kurulum varsa önce kaldırılır (bekleyen siparişler gönderildikten sonra).
4. Google geliştirici doğrulaması 2027'de genişliyor; Türkiye tarihi bulunamadı, `KURULUM.md` §4 izlenmeli.
