# Faz 7 planı — Barkod okuma (açık kaynak motor)

**Tarih:** 2026-12-26 · Onaydan sonra ilk iş: bu plan `docs/faz-7-plan.md` olarak yazılır (diğer fazlarla aynı ad düzeni); biten görevin satırına ✅ konur.

## Context
Ürün bugün yalnızca listeden veya aramadan bulunuyor. Bu faz sonunda kullanıcı barkodu telefonda kamerayla okutur ya da elle yazar, ürünü ve
fiyatını görür, adet seçip sepete ekler ve sıradaki ürüne geçer.

**Bitti tanımı (CLAUDE.md §6):** Kamera izni yönetiliyor, web'de manuel giriş var.

### Kullanıcı kararları (2026-12-26)
- Okuma motoru **açık kaynak** olacak: Google ML Kit kullanılmaz. CLAUDE.md'deki `mobile_scanner` Android'de ML Kit kullandığı için elendi.
- Okuma sepete doğrudan yazmaz: önce ürün kartı çıkar, adet seçilir, "Sepete ekle"ye basılır. Ekran açık kalır.
- Web'de yalnızca manuel giriş. Mobilde (Android telefon ve tablet) hem kamera hem manuel giriş.
- Ekran tüm rollere açık.

**Düzeltme:** Soruda "Personel sipariş veremiyor" denmişti; bu yanlıştı. Kodda ve kararlarda (D-028 notu, D-044) dört rol de sipariş verir.
Bu yüzden "Sepete ekle" Personel'e de görünür; mevcut `canPlaceOrders` kuralı değişmez.

### Engel: bu bilgisayarda Android SDK yok
`flutter doctor` Android SDK'yı bulamıyor, bağlı cihaz da yok. Görev 1–5 ve web bundan etkilenmez. Kameranın derlenmesi ve denenmesi için
**kullanıcının** Android Studio'yu (ücretsiz) kurması ve telefonu bağlaması gerekir. O zamana kadar faz "tamamlandı" sayılmaz.

## Tasarım

**Backend değişmez.** `GET /products?barcodes=…` ucu var; yetkiyi ve müşteri fiyatını sunucu çözüyor. Migration yok.

**Paket: `flutter_zxing` 4.2.0** (MIT; motoru zxing-cpp, Apache 2.0). 5.0 beta kullanılmaz.
- Açıklamasına ve bağımlılık listesine göre ML Kit ve Play Services içermez. Cihazda, internetsiz okur (Faz 8 için de gerekli). ABI başına yaklaşık 2,7 MB.
- Bedeli: geliştiricisine göre hasarlı ve uzaktaki kodu ML tabanlı okuyucular daha iyi okur. Gerçek ürünlerle telefonda denenir.
- Motor derlemede C++'tan üretilir; `flutter test` de bilgisayarda C++ derleyicisi ister. Bu bilgisayarda Visual Studio C++ araçları var,
  CI'da (Ubuntu) görev 1'de denenir. İlk derleme uzun sürer.
- Uymazsa (sürüm çakışması, derlenmeme) durulur ve kullanıcıya sorulur. Bilinen diğer aday `qr_code_scanner_plus` yalnızca bakım modunda.

**Ekran: `/scan`** (tam ekran, sekmelerin üstünde; katalogda arama alanının yanındaki düğmeyle açılır)
- Telefon: üstte kamera, altta manuel giriş ve ürün kartı. Geniş ekran: kamera solda, panel sağda. Web: yalnızca panel.
- Manuel alan rakam alır (en fazla 32), Enter ile arar. USB okuyucu da böyle çalışır; web'de alan odaklı açılır, eklemeden sonra odak geri gelir.
- Kart: görsel, ad, barkod, seçili müşterinin fiyatı, adet, "Sepete ekle", "Vazgeç". Ürün sepetteyse mevcut adet yazar; eklenen adet üstüne eklenir.
- Durumlar: aranıyor, bulunamadı (barkodla birlikte), bağlantı hatası + "Tekrar dene".

**Okuma kuralları**
- Biçimler: EAN-13, EAN-8, UPC-A, Code 128, ITF. Rakam dışı içerik ve kontrol hanesi hatalı 13 hane kamerada sessizce atlanır, manuel girişte mesaj verir.
- UPC-A 12 hane gelir, kayıt başında 0 ile 13 hane olabilir (veya tersi). İki biçim tek istekte sorulur, birebir eşleşen önceliklidir.
- Kart açıkken kamera okumaları yok sayılır; yarım kalan adet kaybolmaz. Kart kapanınca aynı barkod, kameradan 2 sn çıkmadan yeniden okunmaz.
- Kart barkoda bağlıdır: müşteri veya oturum değişirse fiyat yeniden istenir, geciken eski yanıt gösterilmez.

**Kamera izni (Android)**
- İzin yalnızca ekran açılınca istenir. Reddedilirse (`CameraPermissionException`) kendi Türkçe ekranımız açıklama, "Tekrar dene" ve
  "Ayarları aç" gösterir; manuel giriş her durumda çalışır.
- "Ayarları aç" için ek paket yok: `MainActivity.kt` içinde küçük bir `MethodChannel`.
- Ayarlardan dönünce kamera yeniden denenir. Arka planda ve ekran kapanınca kamera durur. Kamera yoksa yalnızca manuel giriş kalır.

**Mimari:** Katalog sepeti bilmez (D-010). Tarama ekranı katalogda durur, "Sepete ekle" paneli router'da yuvaya takılır. Paket yalnızca
`barcode_camera.dart` içinde kullanılır ve bir sağlayıcının arkasındadır: web'de `null`, testlerde sahte. Motor ileride tek dosyada değiştirilebilir.

## Görevler

| # | Görev | Katman | Dosyalar | Kim yapar | Bağımlı | Doğrulama |
|---|---|---|---|---|---|---|
| 🟡 1 | Paketi ekle; dolaylılar dahil lisans kontrolü (ML Kit/Play Services yok); CI'ya `flutter build apk --debug` adımı (yerelde SDK olmadan Android derlemesini gösterir) | Altyapı | `pubspec.yaml`, `.github/workflows/ci.yml` | Ana | — | `flutter pub deps`, `flutter test`, `flutter build web`; push onayından sonra CI yeşil |
| ✅ 2 | Barkod kuralları: temizleme, doğrulama, UPC-A eşdeğerleri, tekrar okuma kapısı (saat dışarıdan verilir) | Flutter core | yeni `lib/core/barcode/scanned_barcode.dart`, `scan_gate.dart` | Ana | — | Birim testler |
| ✅ 3 | Tarama sağlayıcıları: etkin barkod, barkoddan ürün | Flutter application | yeni `catalog/application/scan_providers.dart` | Ana | 2 | Birim: bulunamadı, hata, UPC-A, müşteri değişimi |
| ✅ 4 | Manuel girişli tarama ekranı, rota ve katalog düğmesi | Flutter | yeni `catalog/presentation/scan/`, `catalog_screen.dart`, `app_router.dart` | Ana + /yeni-ozellik | 3 | Web'de barkod yaz → kart |
| ✅ 5 | Sepete ekleme paneli. `QuantityStepper`'a yazarken bildirme seçeneği: bugün adet, alan odağı kaybedince işleniyor; "Sepete ekle" eski adedi okumamalı | Flutter | yeni `orders/presentation/widgets/scan_add_panel.dart`, `quantity_stepper.dart` | Ana | 4 | Adet yaz, klavyeyi kapatmadan ekle → doğru adet |
| 🟡 6 | Kamera, izin durumları, fener, yaşam döngüsü, ayarları açma | Flutter + Android | `catalog/presentation/scan/barcode_camera.dart`, `MainActivity.kt` | Ana | 1, 4 | Sahte kamerayla test; CI'da APK; telefonda elle |
| ✅ 7 | Widget testleri: web/mobil yerleşim, izin reddi, bulunamadı, ekleme, dört rol, büyük yazı | Flutter test | `test/features/catalog/scan_screen_test.dart`, `test/features/orders/scan_add_panel_test.dart` | test-yazici | 5, 6 | `flutter test` |
| 🟡 8 | Uçtan uca akışa manuel barkodla ekleme adımı | Flutter test | `integration_test/order_flow_test.dart` | Ana | 5 | Android cihazda `flutter test integration_test` |
| ✅ 9 | Analiz uyarıları (çıkarsa) | Flutter | — | analiz-duzeltici | 7 | `flutter analyze` temiz |
| ✅ 10 | Belgeler: D-049 barkod okuma ve motor seçimi; CLAUDE.md §3.1 ve §6'da `mobile_scanner` → `flutter_zxing`; PROGRESS, README | Docs | `docs/*`, `README.md`, `CLAUDE.md` | Ana | hepsi | — |

🟡 = kod hazır, Android tarafı doğrulanmadı (1: CI derlemesi, 6: telefonda deneme, 8: cihazda çalıştırma).

Görevler tek tek, bu sırayla yürür. Her görevden sonra commit mesajı önerilir; commit ve push onayla yapılır.

### Yeniden kullanılacaklar
- `isValidEan13` (`core/barcode/ean13.dart`), `ProductRepository.getByBarcodes`, `pricingCustomerIdProvider`, `catalogSessionProvider`,
  `productByBarcodeProvider` deseni (`catalog_providers.dart`).
- `CartController.add(product, quantity:)`, `cartProvider`, `CustomerPriceText`, `ProductImage`, `StatusView`, `apiErrorMessage`, `Breakpoints`.

## Bitti tanımının kanıtı

| Madde | Kanıt |
|---|---|
| Kamera izni yönetiliyor | Görev 7: izin reddinde açıklama, düğmeler ve çalışan manuel giriş. Telefonda: izin ver, reddet, kalıcı reddet → ayarlardan aç → geri dön |
| Web'de manuel giriş var | Görev 7: web yerleşiminde kamera yok; barkod + Enter → kart → sepet. Chrome'da elle denenir |

## Güvenlik (Bölüm 8)
- Yeni uç yok; bayi başka müşterinin fiyatını göremez (sunucu kuralı ve mevcut testleri aynen geçerli).
- Barkod istemcide doğrulanır; istek parametreyle gider, adres elle birleştirilmez. Fiyat ve toplam istemciden gönderilmez.
- Kamera görüntüsü kaydedilmez ve sunucuya gönderilmez; okuma cihazda yapılır.
- Birleşmiş Android manifest'i kontrol edilir: `CAMERA` dışında beklenmeyen izin (ör. `RECORD_AUDIO`, `camera` paketinden gelebilir) varsa kaldırılır.
- Bağımlılıklar: yeni paketlerin lisansı ve `flutter pub outdated` gözden geçirilir.

## Doğrulama (kapanış)
1. `/kontrol` (`flutter analyze`, `flutter test`) ve `flutter build web --release --dart-define=USE_FAKE_API=false`. Backend değişmediği için `dotnet test` gerekmez.
2. Elle, Chrome + API: barkod yaz, yanlış kontrol hanesi, kayıtlı olmayan barkod, müşteri fiyatı, sepete ekleme.
3. Elle, Android telefon (SDK kurulduktan sonra): gerçek ürünlerle okuma hızı ve küçük/kıvrımlı etiketler, izin senaryoları, fener,
   arka plana alıp dönme, art arda üç ürün.
4. `docs/token-olcum.md` için kullanıcıdan `/cost` çıktısı istenir.

## Kapsam dışı
Web'de kamera, iOS, ürün formunda barkod okutma, QR kod, çevrimdışı ürün arama (Faz 8), koli barkodundan koli adedi çıkarma.
