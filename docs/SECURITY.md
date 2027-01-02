# Güvenlik denetimi

**Tarih:** 2027-01-02 (Faz 12; ilk denetim 2026-12-29, Faz 10) · **Kapsam:** [CLAUDE.md](../CLAUDE.md) §8; OWASP ASVS 5.0, OWASP API Security Top 10 (2023), OWASP MASVS ve NIST SSDF'nin ilgili maddeleri.
**Sonuç:** §8'deki bütün maddeler karşılanıyor; bilinen kritik veya yüksek önemde açık yok. Karşılanmayan ASVS Seviye 2 maddeleri [aşağıda](#standartlara-göre-durum). Bu, kod incelemesi ve otomatik testlere dayanan bir iç denetimdir; bağımsız sızma testi veya sertifika değildir.

Dosya dosya inceleme kaydı: [faz-12-inceleme.md](faz-12-inceleme.md). Açık bildirimi: [SECURITY.md](../SECURITY.md).

Kanıt sütunundaki test adları `backend/tests/KatalogSiparis.IntegrationTests` içindedir. Testler gerçek SQL Server (LocalDB) ve gerçek HTTP hattıyla çalışır.

## Standartlara göre durum

| Alan | Durum | Dayanak |
|---|---|---|
| Kimlik doğrulama (ASVS V6) | Karşılanıyor, iki adımlı giriş hariç | `PasswordPolicy`, 5 hatada kilit, `ChangePasswordTests` |
| Oturum (V7) | Karşılanıyor | Sunucuda iptal edilen oturum, 30 gün üst sınır (D-060) |
| Yetki (V8; API1, API3, API5) | Karşılanıyor | Nesne bazlı kapsam sorguda, rol politikaları, `PolicyTests` |
| Girdi ve enjeksiyon (V1, V2) | Karşılanıyor | Ham SQL yok; `SourceRulesTests` yenisini engeller |
| Kaynak tüketimi (API4) | Karşılanıyor | İstek, sayfa, dosya ve rapor aralığı sınırları |
| Dosya (V5) | Karşılanıyor | İçerik denetimi, EXIF temizliği |
| İletişim (V12) ve veritabanı bağlantısı (V13) | Karşılanıyor | HTTPS zorunlu; üretimde şifresiz SQL bağlantısıyla açılmaz; `app-login.ps1` ile en az yetki |
| Android (MASVS) | Karşılanıyor: depolama, ağ, izinler, güncelleme | Güvenli depo, yedekleme kapalı, izin listesi CI'da sabit, güncellemede imza denetimi. Root algılama ve sertifika sabitleme yok |
| Geliştirme süreci (NIST SSDF) | Kısmen | CI'da test, analiz, açık taraması, sabitlenmiş eylemler. Zorunlu ikinci kişi incelemesi yok |

**Açık kalan Seviye 2 maddeleri**
- **İki adımlı giriş (MFA) yok.** Özellikle yönetici hesapları için önerilir; ayrı bir faz işidir.
- Kullanıcı açık oturumlarını listeleyip tek tek kapatamaz; şifre değiştirmek diğerlerinin hepsini kapatır.
- Güvenlik olayları dosyaya yazılır; ayrı bir sisteme aktarılmaz ve uyarı üretmez.

## Faz 12'de kapatılan açıklar

| # | Bulgu | Çözüm | Kanıt |
|---|---|---|---|
| B1 | Pasif, şifresi sıfırlanmış veya çıkış yapmış kullanıcının belirteci 15 dk daha geçerliydi | Her istekte oturum denetimi (D-060) | `Access_token_stops_working_as_soon_as_the_session_ends` |
| B2 | Oturum sonsuza kadar yenilenebiliyordu | 30 gün sınırı | `Session_ends_30_days_after_login_even_if_it_is_refreshed` |
| B3 | Kullanıcı şifresini değiştiremiyordu; yönetici biliyordu | `POST /auth/password` ve ekran | `ChangePasswordTests` |
| B4 | `password123` kabul ediliyordu | Yaygın şifre ve e-posta denetimi (D-061) | `Weak_same_or_email_based_password_is_400` |
| B5 | Hash tur sayısı güncel değerin altındaydı | 220.000 tur; eski hash girişte yenilenir | `Old_iteration_hash_is_renewed_at_login` |
| B6 | Geliştirme sunucusunun bağlantı dizesi üretim için de varsayılandı | `appsettings.Development.json`; üretimde boşsa açılmaz | `HostingTests`, `StartupTests` |
| B7 | Üretimde veritabanı şifrelemesi zorunlu değildi | Açılışta denetim | `ConnectionSecurityTests` |
| B8 | API için düşük yetkili veritabanı hesabı yoktu | `app-login.ps1` ve ayrı `migrate` komutu | [DEPLOYMENT.md](DEPLOYMENT.md) |
| B9 | CI eylemleri değiştirilebilir etiketle çalışıyordu, kod taraması yoktu | SHA ile sabit, salt okunur izin, CodeQL (depo açıkken), Dependabot | `.github/` |
| B10 | `Server` başlığı, eksik başlıklar; bilinmeyen e-postayla deneme loglanmıyordu | Başlıklar tamam, deneme e-postasız loglanır | `HostingTests`, `LogPrivacyTests` |

Ek bulgular (görsellerdeki konum bilgisi, çift sipariş riski ve diğerleri) inceleme kaydındadır.

## Faz 10'da kapatılan açıklar

| Bulgu | Etki | Çözüm |
|---|---|---|
| Benzersiz indeks hatası, SQL Server'ın mesajıyla loglanıyordu | Çakışan e-posta log dosyasına yazılıyordu | Mesajdaki değer loglanmaz (`SafeExceptionText`); `LogPrivacyTests` düzeltmeden önce başarısızdı |
| Web'de yenileme anahtarı tarayıcı deposundaydı | XSS olursa oturum çalınabilirdi | HttpOnly çerez (D-054) |
| Proxy arkasında gerçek IP okunmuyordu; her uç için istek sınırı yoktu | Giriş sınırı herkesi birlikte kilitlerdi | `Proxy:KnownProxies`, kullanıcı/IP başına dakikada 600 istek |
| Üretim, `AllowedHosts=*` gibi ayarlarla açılabiliyordu | Sahte Host başlığı | Eksik ayarla uygulama açılmaz |
| Üretimde ilk yönetici oluşturulamıyordu | Elle SQL yazma ihtiyacı | `create-admin` komutu |
| Silinen müşterinin kişisel verisi kalıcıydı | KVKK | Anonimleştirme (D-053) |
| Android release paketi debug anahtarıyla imzalanıyordu | Herkes "güncelleme" imzalayabilirdi | `key.properties`; dosya yoksa paket imzasız kalır |

## Kontrol listesi

### Kimlik ve yetki
| Madde | Kanıt |
|---|---|
| Şifreler hash'li | ASP.NET Core `PasswordHasher` (PBKDF2, 220.000 tur); `Login_response_does_not_leak_password_hash_and_refresh_token_is_stored_hashed` |
| Kilitlenme ve aynı hata mesajı | 5 hatada 15 dk; `Five_failures_lock_the_account_...`, `Wrong_password_and_unknown_email_get_the_same_401` |
| 15 dk erişim, rotasyonlu ve hash'li yenileme anahtarı | `Access_token_expires_after_15_minutes`, `Refresh_rotates_the_token_and_reuse_of_old_token_revokes_the_whole_session` |
| Her uçta kimlik, rol ve nesne bazlı yetki | `MapControllers().RequireAuthorization()`; kapsam sorguda (`OrderAccess.Scope`, `CustomerAccess`); `Dealer_and_sales_rep_cannot_see_other_customers_orders`, `Dealer_always_gets_own_prices_and_never_base_price`, `Orders_file_has_only_visible_orders_...` |
| Asıl rol kontrolü sunucuda | Yönetim uçlarının testlerinde diğer roller doğrudan API'ye istek atıp 403 alır |

### Veri ve girdi
| Madde | Kanıt |
|---|---|
| Doğrulama ve izinli alanlar | FluentValidation; entity değil ayrı giriş kayıtları; `Prices_come_from_server_and_client_price_fields_are_ignored` |
| Ham SQL yok | `SourceRulesTests` `src/` içinde ham SQL bulursa test kırılır; `Like_wildcards_are_plain_characters` |
| Fiyat ve toplam istemciden alınmaz | `expectedGrandTotal` yalnızca siparişi durdurabilir (D-051); `Different_expected_total_is_rejected_...` |
| Dosya yükleme | Görsel 2 MB, Excel 5 MB; tür içerikten; dosya adı sunucuda; `Invalid_file_is_400_and_old_image_stays`, `Non_numeric_barcode_never_becomes_a_file_name` |
| Sayfalama üst sınırı 100 | `List_is_paged_capped_and_has_no_personal_fields`; Excel dosyaları 20.000 satırla sınırlı |

### Altyapı
| Madde | Kanıt |
|---|---|
| Repoda gizli değer yok | Dosyalarda ve git geçmişinde özel anahtar, API anahtarı ve JWT taraması boş. Tek şifre, CI'daki geçici test konteynerine ait. `Api_does_not_start_without_a_strong_jwt_key` |
| HTTPS, HSTS, güvenlik başlıkları | `Production_sends_hsts_and_rejects_unknown_hosts`; CSP API'de `default-src 'none'`, web'de ayrı (`Web_app_is_served_with_its_own_csp_...`) |
| CORS | `Production_cors_allows_credentials_only_for_listed_origins` |
| İstek sınırı | Giriş dakikada 5, yenileme 30, Excel 20, genel 600; `Login_is_rate_limited`, `Every_endpoint_has_a_global_limit_per_user` |
| Hata ayrıntısı ve Swagger | `Unhandled_exception_returns_problem_details_without_internal_details`, `Swagger_is_not_exposed_in_production` |
| Loglarda kişisel veri yok | `LogPrivacyTests`; istek gövdesi ve sorgu dizesi loglanmaz |

### İstemci
| Madde | Kanıt |
|---|---|
| Token güvenli depoda | Android: `flutter_secure_storage`. Web: erişim anahtarı bellekte, yenileme anahtarı HttpOnly çerezde; gerçek Chrome'da `localStorage` ve `document.cookie` boş |
| Gömülü gizli anahtar yok | `tool/check_release_bundle.dart` web ve APK'da demo bilgisi arar (CI); derlemeye yalnızca API adresi girer |
| Android release | R8 açık, anahtar `.gitignore`'da, adres `https` değilse uygulama açılmaz |

### Bağımlılıklar
| Madde | Kanıt |
|---|---|
| `dotnet list package --vulnerable --include-transitive` | 6 projede temiz; CI her push'ta tekrarlar |
| `flutter pub outdated` | Gözden geçirildi. Ana sürümü geride olanlar: `flutter_riverpod` 2→3, `go_router` 14→18, `cached_network_image` 3→4, `flutter_lints` 5→6. Backend'de `xunit` 2 yerini `xunit.v3`'e bırakıyor. Yükseltmeler ayrı bir iştir |

### KVKK
| Madde | Kanıt |
|---|---|
| Gerekli veri | Listelerde vergi no, telefon, adres yok: `List_is_paged_capped_and_has_no_personal_fields`, `Response_has_no_personal_data` |
| Silme ve anonimleştirme | `No_table_keeps_the_personal_data_and_the_order_stays` bütün tablolardaki metin sütunlarını tarar |
| Erişim kaydı | Müşteri ayrıntısı ve müşteri Excel'i `AuditLogs`'a değerler olmadan yazılır: `Detail_is_audited_without_personal_values`, `Customers_file_excludes_deleted_and_download_is_audited_without_values` |

## Uç × rol

| Uçlar | Admin | Personel | Temsilci | Bayi | Girişsiz |
|---|---|---|---|---|---|
| Giriş, yenileme, çıkış, `/health`, ürün görselleri | ✓ | ✓ | ✓ | ✓ | ✓ |
| Katalog, marka ve kategori okuma | ✓ | ✓ | ✓ (kendi müşterisinin fiyatı) | ✓ (kendi fiyatı) | – |
| Sipariş verme, okuma, Excel | Hepsi | Hepsi | Atanmış müşteriler | Kendi müşteri kaydı | – |
| Sipariş durumu, izinsiz (D-057) | ✓ | Kendi siparişi, onaydan önce | Kendi siparişi, onaydan önce | Onaydan önce iptal | – |
| Sipariş durumu, yönetici izniyle | Gerekmez | Hepsi | Atanmış müşteriler | Verilemez | – |
| Müşteri okuma | Hepsi | Hepsi | Atanmış | Kendisi | – |
| Raporlar ve Excel'leri, fiyat listesi okuma | ✓ | ✓ | – | – | – |
| Çevrimdışı müşteri fiyatları | – | – | ✓ (atanmış) | – | – |
| Ürün, marka, müşteri, fiyat ve kullanıcı yönetimi; içe aktarma; ürün, fiyat ve müşteri Excel'i; anonimleştirme | ✓ | – | – | – | – |

## Kabul edilen riskler

- **Sunucu adresi** APK'dan okunabilir; gizli sayılmaz. Koruma giriş, yetki ve istek sınırıdır.
- **İmza anahtarı** GitHub'da secret olarak durur (D-059). GitHub hesabında iki adımlı doğrulama açık olmalıdır.
- **CodeQL** yalnızca depo herkese açıkken ücretsizdir; depo gizli yapılınca tarama durur, diğer denetimler sürer.
- **Önceden yüklenmiş görseller** kendiliğinden temizlenmez; konum bilgisi, görsel yeniden yüklenince silinir.
- **Sipariş notu** serbest metindir; içine yazılmış kişisel bilgi anonimleştirmede silinmez. Ekrandaki uyarı bunu söyler.
- **Eski yedekler** anonimleştirilen müşteriyi içerir. `backup.ps1` 30 günden eski yedekleri siler.
- **İndirilen Excel dosyaları** uygulamanın denetiminden çıkar; müşteri listesini koruma sorumluluğu indirendedir.
- **Kullanıcı listesi** (ad, e-posta; yalnızca Admin) her görüntülemede denetim kaydına yazılmaz; yazılan, müşteri kişisel verisine erişimdir.
- **`/health` ve ürün görselleri** girişsiz açıktır; kişisel veya ticari bilgi taşımaz (D-031).
- **`style-src 'unsafe-inline'`** web'de gereklidir: Flutter stilleri satır içi yazar. Script için böyle bir izin yoktur.
