# Faz 8 planı: Çevrimdışı katalog ve sipariş kuyruğu

**Tarih:** 2026-12-26 · Onaydan sonra ilk iş: bu plan `docs/faz-8-plan.md` olarak yazılır, biten görevin satırına ✅ konur.

## Özet
- **Sonuç:** Android'de internet yokken katalog açılır. Temsilci ve Bayi sipariş verir, sipariş telefonda bekler ve bağlantı gelince gönderilir.
- **Kim neyi görür:** Bayi kendi fiyatını, Temsilci atanmış tüm müşterilerinin fiyatlarını, Admin ve Personel yalnızca genel fiyatları.
- **Fiyat değiştiyse:** Sipariş gönderilmez; eski ve yeni toplam gösterilir, kullanıcı onaylar.
- **Backend:** Bir yeni okuma ucu ve sipariş isteğine bir isteğe bağlı alan. Migration yok.
- **Yeni paketler:** `drift`, `path_provider`; yalnızca geliştirmede `drift_dev`, `build_runner`.
- **Gönderim uygulama açıkken yapılır.** Uygulama kapalıyken sipariş bekler, açılınca gider.

**Çelişki (CLAUDE.md §6):** "Her fazı bitirmeden sonrakine geçme" diyor, ama Faz 7'nin gerçek telefonda denemesi bekliyor. Bu planı onaylamak, o deneme
açık kalırken Faz 8'e başlamak demektir. Faz 7 "tamamlandı" yazılmaz. İki fazın telefon denemesi birlikte yapılabilir.

## Context
Katalog bugün her açılışta sunucudan geliyor. Sahada bağlantı kesilince ürünler görünmüyor, sipariş gönderimi hata veriyor.

**Bitti tanımı:** İnternet yokken katalog açılıyor, sipariş kuyruğa alınıyor.

### Kullanıcı kararları (2026-12-26)
- Yalnızca Android. Web bugünkü gibi internet ister.
- Kuyruk otomatik gönderilir; fiyat değiştiyse kullanıcıya sorulur.
- Temsilcide atanmış tüm müşterilerin fiyatları iner. Admin ve Personel'de yalnızca genel fiyatlar iner; internetsiz sipariş veremezler.
- Çıkışta bekleyen sipariş varsa uyarılır. Sipariş saklanır ve yalnızca aynı kullanıcı girince gider. Katalog ve fiyatlar silinir.

## Tasarım

### Backend
1. **`GET /api/v1/offline/customer-prices?page&pageSize`** (yalnızca Satış Temsilcisi, `pageSize` en fazla 20)
   - Atanmış aktif müşterileri döner: kimlik, kod, unvan, şehir ve genel fiyattan farklı kaynaklı (`Special`, `CustomerList`) ürün fiyatları.
   - Kapsam `CustomerAccess.Visible()`, öncelik `PricePriority.Pick`, liste geçerliliği `PricePriority.IsActive` ile. Sayfa başına sabit sayıda sorgu.
   - Öncelik kuralı istemciye taşınmaz (D-032): telefon yalnızca "müşterinin satırı varsa o, yoksa genel fiyat" der.
2. **`POST /orders` gövdesine isteğe bağlı `expectedGrandTotal`** (metin, D-030)
   - Yalnızca karşılaştırılır, siparişe yazılmaz. Sunucunun toplamı farklıysa sipariş açılmaz: 409, `code: "price-changed"`, `currentGrandTotal`.
   - Kontrol idempotency aramasından **sonra** yapılır. İlk denemede sunucuya ulaşmış ama yanıtı kaybolmuş sipariş, fiyat değişse de 200 ile döner.
   - CLAUDE.md §4 "istemciden toplam kabul edilmez" kuralı korunur; bu istisna olmayan kullanım kurala not düşülür.

### Telefondaki veritabanı (`lib/core/database/`)
- Tablolar: ürün, marka, kategori, müşteri, müşteri fiyatı, eşitleme bilgisi (kullanıcı, zaman), bekleyen sipariş ve satırları. Tutarlar kuruş `int`.
- Üretilen `.g.dart` dosyası commit'lenir; CI'da kod üretimi gerekmez.
- `drift_flutter` kullanılmaz, çünkü bakımı biten SQLite paketlerini de getiriyor. Veritabanı `drift/native.dart` ile açılır.
- Web'de ve sahte modda sağlayıcı `null` döner; davranış bugünkü gibi kalır.
- Dosya ayrıca şifrelenmez, uygulamanın özel klasöründedir. Android yedeklemesi kapatılır, fiyatlar buluta gitmez. Telefon numarası ve vergi no saklanmaz.

### Eşitleme
- Zamanı: girişte; bağlantı gelince veya uygulama öne gelince veri 1 saatten eskiyse; menüdeki "Şimdi güncelle" ile.
- Önce her şey indirilir, sonra tek işlemde eskisinin yerine yazılır. Yarım inen veri hiç görünmez. Ürün sayısı toplamla tutmazsa bir kez baştan denenir.
- Veri kullanıcı kimliğine bağlıdır; başka kullanıcıya gösterilmez. Çıkışta ve oturum düşünce silinir, kuyruk kalır.

### Okuma
- Mevcut depoların önüne sarmalayıcı gelir: önce sunucu, **yalnızca bağlantı hatasında** yerel veri. 401, 403, 404 yerel veriye düşmez.
- Çevrimdışı olduğu anlaşılınca istekler beklemeden yerelden döner; 30 sn'de bir `/auth/me` ile bağlantı yoklanır. Ek bağlantı paketi yok.
- Bağlantı durumu değişince liste ilk sayfadan yüklenir; sunucu ve yerel sayfalar karışmaz.
- Yerel arama ve sıralama `normalizeForSearch` ve `compareTurkish` ile; alt kategoriler `categoryWithDescendants` ile. Barkod ekranı da aynı depodan çalışır.
- Fiyatı telefonda olmayan müşteri seçiliyse genel fiyat **gösterilmez**; "Bu müşterinin fiyatları cihazda yok" yazar.
- Görseller: daha önce açılmış olanlar önbellekten gelir, diğerlerinde yer tutucu görünür.

### Kuyruk
- Bağlantı yoksa veya istek zaman aşımına uğrarsa sipariş **aynı idempotency anahtarıyla** saklanır, sepet boşalır.
- Sırayla, tek seferde bir gönderim yapılır: açılışta, bağlantı gelince, öne gelince veya "Şimdi gönder" ile. Yalnızca siparişi giren kullanıcının oturumunda.

| Sunucu yanıtı | Sonuç |
|---|---|
| 200 / 201 | Kuyruktan çıkar, sipariş listesi yenilenir |
| 409 `price-changed` | "Onay bekliyor": eski ve yeni toplam; "Yeni fiyatla gönder" veya "Sil" |
| Diğer 400 / 403 / 404 / 409 | "Gönderilemedi": sunucunun mesajı; "Sepete al" veya "Sil" |
| Bağlantı hatası, 401, 429, 5xx | Bekler, sonra yeniden denenir |

- Sunucuya ulaşmış olabilecek (yanıtı gelmemiş) sipariş, kesin yanıt alınana kadar silinemez. Yoksa kullanıcı sildiğini sanır ama sipariş açılmış olur.

### Ekranlar
- Tüm sekmelerin üstünde şerit: "Çevrimdışı · fiyatlar 26.12.2026 14:30 tarihli". Veri 7 günden eskiyse uyarı rengi.
- Siparişler ekranının üstünde "Bekleyen siparişler" bölümü; işlem gerekenler için sekmede rozet.
- Kullanıcı menüsünde son güncelleme zamanı, "Şimdi güncelle" ve çıkış uyarısı.

## Görevler

| # | Görev | Katman | Dosyalar | Kim yapar | Bağımlı | Doğrulama |
|---|---|---|---|---|---|---|
| 1 ✅ | Paketler, tablolar, veritabanını açma (web'de `null`); lisans kontrolü | Altyapı | `pubspec.yaml`, `lib/core/database/` | Ana | - | `flutter test`, `flutter build web`, `flutter build apk --debug` |
| 2 ✅ | Android: `allowBackup=false`, `INTERNET` iznini ana manifest'e açıkça ekle (şu an yalnızca eklentilerden gelebilir) | Android | `AndroidManifest.xml`, `ci.yml` | Ana | - | CI izin kontrolü |
| 3 ✅ | Müşteri fiyatları servisi, `SalesRepOnly` politikası | Application, Api | `Application/Offline/`, `Policies.cs` | Ana | - | Birim testi |
| 4 ✅ | Uç, DTO, validator ve entegrasyon testleri | Api | `OfflineController.cs`, `OfflinePricesTests.cs` | backend-yazici | 3 | 200, 400, 401, 403; aşağıdaki eşitlik testi |
| 5 ✅ | `expectedGrandTotal` kontrolü | Application, Api | `OrderCreationService.cs`, `OrderModels.cs`, hata eşlemesi, `OrderCreateTests.cs` | Ana | - | Eşit → 201; farklı → 409 ve kayıt yok; mevcut anahtar → 200; alan yok → bugünkü gibi |
| 6 ✅ | Bağlantı durumu ve yoklama | core | `lib/core/network/connection_status.dart` | Ana | - | Birim testi |
| 7 ✅ | Yerel ürün ve müşteri depoları, sarmalayıcılar | catalog, customers | `data/offline_*_repository.dart`, iki `*_providers.dart` | Ana + /yeni-ozellik | 1, 6 | Yerel ve sahte depo aynı sorguda aynı sonuç; 403 yerele düşmez |
| 8 ✅ | Eşitleme ve kullanıcı değişince temizlik | offline | `lib/features/offline/`, `app.dart` | Ana | 4, 7 | Yarıda kesilen eşitleme eskiyi bozmaz; başka kullanıcı veriyi görmez |
| 9 ✅ | Kuyruk: saklama, gönderim, sonuç eşlemesi | orders | `pending_order*.dart`, `order_providers.dart`, `api_order_repository.dart` | Ana | 1, 5, 6 | Zaman aşımı + tekrar = tek sipariş; tablodaki her satır için test |
| 10 ✅ | Şerit, bekleyen siparişler, menü, çıkış uyarısı, rozet | presentation | `app_shell.dart`, `orders_screen.dart`, `cart_screen.dart`, `user_menu_button.dart` | Ana + /yeni-ozellik | 8, 9 | `flutter analyze`, büyük yazı ve dar ekran |
| 11 ✅ | Widget testleri | test | `test/features/offline/`, `test/features/orders/` | test-yazici | 10 | `flutter test` |
| 12 ✅ | Uyarılar, `/kontrol`, belgeler | hepsi | `PROGRESS`, `DECISIONS` (D-050 çevrimdışı veri, D-051 kuyruk ve fiyat kontrolü), README, CLAUDE.md §4 notu | analiz-duzeltici, Ana | 11 | Aşağıdaki kapanış |

Görevler tek tek yapılır. Her birinin sonunda commit mesajı önerilir; onaysız commit atılmaz.

**Durma noktası:** Görev 1'de sürüm çakışması çıkar veya Android derlenmezse durup size sorarım.

## Doğrulama
1. **Otomatik:** `flutter analyze`, `flutter test`, `dotnet build`, `dotnet test`.
2. **Fiyat eşitliği (entegrasyon):** her atanmış müşteri ve ürün için "genel fiyat + inen satır", `GET /products?customerId=` fiyatıyla aynı.
3. **"Katalog açılıyor" (emülatör + gerçek API):** temsilciyle gir, eşitle, uçak modunu aç, uygulamayı kapatıp aç. Liste, arama, filtre, detay, barkod ve müşteri fiyatı çalışmalı. Bayiyle tekrarla.
4. **"Sipariş kuyruğa alınıyor":** uçak modunda sipariş ver, uygulamayı kapatıp aç, sipariş duruyor olmalı. Bağlantıyı aç: sunucuda tek sipariş oluşmalı.
5. **Fiyat değişimi:** kuyruktayken Admin fiyatı değiştirsin; onay istenmeli, onaydan önce sunucuda sipariş olmamalı.
6. **Çıkış:** bekleyen siparişle çık, başka kullanıcıyla gir: sipariş ve eski fiyatlar görünmemeli. İlk kullanıcı dönünce sipariş gitmeli.

## Güvenlik (Bölüm 8)
- Nesne bazlı yetki: yeni uç yalnızca temsilcinin kendi müşterilerini döner; başka temsilcinin müşterisi testle aranır.
- Fiyat ve toplam istemciden alınmaz; `expectedGrandTotal` yalnızca reddetmeye yarar.
- Sayfalama üst sınırı 20. Token yine `flutter_secure_storage`'da, veritabanına yazılmaz.
- KVKK: telefonda müşteriden yalnızca kod, unvan ve şehir; çıkışta silinir. Uygulama açılmadan kaybolan telefondaki veri uzaktan silinemez.
  Kullanıcı pasifleştirilirse veri, telefon ilk bağlandığında silinir.

## Kapsam dışı
Web'de çevrimdışı kullanım, arka planda gönderim, tüm görsellerin önceden inmesi, gönderilmemiş sepetin uygulama kapanınca saklanması, çevrimdışı sipariş geçmişi ve yönetim ekranları.
