# Faz 11 planı: Yönetici izniyle sipariş durumu değişikliği

> Onaydan sonra ilk iş: bu dosya `docs/faz-11-plan.md` olarak kaydedilir. Biten görevin satırına ✅ konur.

## Context
Bugün Personel her siparişin durumunu serbestçe değiştiriyor (D-039). Satış Temsilcisi ise gönderilmiş siparişe hiç dokunamıyor. Durum değişikliği sevkiyatı ve faturayı etkilediği için kullanıcı bunu yönetici iznine bağlamak istedi (D-044) ve biçimini bu faza bıraktı.

**Bitti tanımı:** İzinsiz müdahale reddediliyor; izinli müdahale ve izni veren yönetici geçmişe yazılıyor (testli).

### Kullanıcı kararları (2027-01-01)
- **Kalıcı yetki:** Admin, kullanıcı ekranında izni açar veya kapatır. Değişiklik başına onay ve talep ekranı yok.
- **Tek izin:** ilerletme ve iptal birlikte. Temsilci yalnızca atanmış müşterilerinin siparişlerinde kullanır.
- **İzinsiz kullanıcı**, kendi girdiği siparişi Gönderildi durumundayken iptal edebilir.

**Çelişki:** CLAUDE.md §6 "fazı bitirmeden sonrakine geçme" diyor; Faz 6-10'un elle denemeleri hâlâ açık. Bu planı onaylamak, onlar açıkken başlamak demektir.

## Tasarım

### Kim ne yapabilir (`OrderWorkflow`, tek yer)
| Rol | İzinsiz | İzinli |
|---|---|---|
| Admin | Geçerli her geçiş | İzin gerekmez |
| Personel | Kendi siparişi: Taslak → Gönderildi/İptal, Gönderildi → İptal | Her siparişte geçerli her geçiş |
| Satış Temsilcisi | Personel ile aynı | Atanmış müşterilerinin siparişlerinde geçerli her geçiş |
| Bayi | Değişmez (D-044) | İzin verilemez |

- `IsAllowedByRole(...)` izinsiz kuralı, `IsAllowed(..., hasPermission)` toplam kuralı verir. `AllowedFor` da izni parametre alır.
- Hata sırası değişmez: 404 → 409 → 403. İzinsiz Personel ve Temsilciye mesaj: "Sipariş durumunu değiştirme izniniz yok; yöneticinizden izin isteyin."
- Sipariş oluşturma değişmez; oluştururken yapılan Taslak → Gönderildi geçişi izin istemez.

### İznin saklanması
- `User.OrderStatusGrantedByUserId` (int?) ve `OrderStatusGrantedAt` (UTC). Ayrı bir bool sütunu yok: izin var = veren dolu. `CanChangeOrderStatus` bundan hesaplanır.
- İzin **her istekte veritabanından** okunur, JWT'ye konmaz. Geri alınınca 15 dakikalık token beklenmeden biter, oturum kapatmak gerekmez. Sorgu kullanıcının aktif olmasını ve rolünün token'daki rolle aynı olmasını da arar.
- İzin zaten açıkken kayıt güncellenirse ilk veren korunur. Rol değişirse eski izin düşer; istekte açıkça `true` varsa yeni izin sayılır.
- `CanChangeOrderStatus` güncellemede `bool?`: gönderilmezse izin olduğu gibi kalır (eski APK izni sessizce silmesin). Admin veya Bayi için `true` → 400.
- İzni veren Admin sonradan pasif olursa izin sürer; geri almak ayrı bir işlemdir.

### Geçmiş
- `OrderStatusHistory.AuthorizedByUserId` (int?): izin veren Admin'in kopyası; izin sonradan kalksa da değişmez.
- Yalnızca geçiş izin sayesinde yapıldıysa dolar. Admin, bayi ve kendi siparişini iptal eden kullanıcıda boştur.
- `OrderStatusHistoryDto.AuthorizedByName` bayiye boş döner (iç bilgi).
- İzin açma ve kapama `AuditLogs`'a yazılır (`UserService.Snapshot` alanı).

### Migration `OrderStatusPermission`
İki tabloya yukarıdaki sütunlar ve yabancı anahtarlar (Restrict). Kısıtlar: veren ve tarih birlikte dolu ya da boş; izin yalnızca Staff ve SalesRep rolünde.

**Geçiş etkisi:** mevcut tüm Personel **izinsiz** başlar; Admin izin verene kadar başkasının siparişini ilerletemez. Seed kullanıcıları da izinsizdir.

## Görevler

| # | Görev | Katman | Dosyalar | Kim yapar | Bağımlı | Doğrulama |
|---|---|---|---|---|---|---|
| 1 ✅ | Kural matrisi, `User` izin ver/geri al metotları, `Order.ChangeStatus`'a `authorizedByUserId` | Domain | `OrderWorkflow.cs`, `User.cs`, `Order.cs`, `OrderStatusHistory.cs`, `OrderWorkflowTests.cs` | Ana oturum | — | Bütün rol × izin × sahiplik × geçiş matrisi birim testte |
| 2 ✅ | EF ayarı ve migration | Infrastructure | `UserConfiguration.cs`, `OrderStatusHistoryConfiguration.cs`, `Migrations/`, `ModelConfigurationTests.cs` | Ana oturum | 1 | Migration test veritabanında ve `SUAYB`'de uygulanıyor |
| 3 ✅ | İznin okunması ve uygulanması, geçmiş kaydı, 403 mesajı | Application | `OrderService.cs`, `OrderModels.cs`, `OrdersController.cs` (açıklama) | Ana oturum | 2 | Görev 5 testleri |
| 4 ✅ | İzin verme kuralı: ekleme, güncelleme, rol değişimi, denetim kaydı | Application | `UserService.cs`, `UserModels.cs` | Ana oturum | 2 | Görev 5 testleri |
| 5 ✅ | Entegrasyon ve validator testleri | Test | `OrderStatusTests.cs`, `UsersTests.cs`, `UserValidatorTests.cs`, `TestAuth.cs` | backend-yazici | 3, 4 | `dotnet test` |
| 6 ✅ | Kullanıcı formunda "Sipariş durumunu değiştirebilir" anahtarı (yalnızca Personel ve Temsilci; veren ve tarih altında), listede işaret | Flutter | `lib/features/users/` | Ana oturum | 4 | Telefon ve geniş ekran widget testi |
| 7 ✅ | Geçmişte "İzin veren: …", izinsiz kullanıcıya açıklama metni, sahte depoda aynı kurallar | Flutter | `lib/features/orders/` (`order_workflow.dart`, `fake_order_repository.dart`, `api_order_repository.dart`, `order_status_change.dart`, `order_status_history.dart`, `order_status_actions.dart`, `order_providers.dart`) | Ana oturum | 3, 6 | Görev 8 testleri |
| 8 ✅ | Widget ve veri testleri | Test | `test/features/users/`, `test/features/orders/` | test-yazici | 6, 7 | `flutter test` |
| 9 ✅ | Belgeler: CLAUDE.md §4, §5, §10; D-057; PROGRESS; README; CHANGELOG; SECURITY.md yetki tablosu | Belge | — | Ana oturum | 8 | — |

- Görevler tek tek çalışır, her görevden sonra commit önerilir. Lint uyarısı çıkarsa `analiz-duzeltici`.
- Flutter düğmeleri zaten sunucunun `allowedTransitions` listesiyle çiziliyor; yeni rol kontrolü eklenmez.
- Yeni paket yok.

### Değişecek mevcut testler
Personelin serbestçe ilerlettiğini varsayan testler yeni kurala göre güncellenir: `OrderWorkflowTests`, `OrderStatusTests` (tam akış, detay, çift tıklama), `order_status_data_test.dart`. Senaryolar silinmez; izinli bir kullanıcıyla sürer, yanına izinsiz hali eklenir. Testler seed kullanıcısının iznini değiştirmez, `CreateUserAsync` ile kendi kullanıcısını açar.

## Bitti tanımının kanıtı

| Madde | Kanıt (entegrasyon testi) |
|---|---|
| İzinsiz müdahale reddediliyor | İzinsiz Personel ve Temsilci başkasının siparişinde 403 alır; durum ve geçmiş değişmez; `allowedTransitions` boş |
| İzinli müdahale çalışıyor | İzinli Personel tam akışı yürütür; izinli Temsilci kendi müşterisinde ilerletir, başka müşteride 404 alır |
| İzni veren geçmişe yazılıyor | Kayıtta değiştiren ve izin veren doğru; izin geri alınınca eski kayıt aynı kalır |
| İzin geri alınınca hemen biter | Aynı access token ile sonraki istek 403 |
| Kendi siparişini iptal | İzinsiz kullanıcı Gönderildi'de iptal eder, Onaylandı'da 403 alır; izin veren alanı boş |
| İzni yalnızca Admin verir | Diğer roller `/users` uçlarında 403; Admin veya Bayi'ye izin 400 |

**Uçtan uca elle deneme:** API ve web açılır. Personel girişinde düğme görünmez → Admin izni açar → Personel siparişi yenileyince düğmeler gelir, onaylar → geçmişte izin veren görünür → bayi girişinde görünmez → izin kapatılır → Personelin sonraki denemesi reddedilir.

**Kapanış:** `/kontrol`, `dotnet build`, `dotnet test`; ardından `docs/token-olcum.md` için `/cost` çıktısı istenir.

## İlgili Bölüm 8 maddeleri
- Rol/politika ve nesne bazlı yetki: izin, `OrderAccess` kapsamını genişletmez.
- Flutter'daki kontrol yalnızca arayüz; karar sunucuda.
- Mass assignment: istemci yalnızca `canChangeOrderStatus` gönderir; izin veren ve tarih sunucuda yazılır.
- KVKK ve loglar: denetim kaydına ad ve e-posta yazılmaz; izin verenin adı bayiye gitmez.
