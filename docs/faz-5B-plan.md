# Faz 5B planı — Bayi sepeti, adet bazlı miktar, bayinin onaydan önce iptali

**Durum:** uygulandı; Chrome + API ile elle deneme bekliyor · **Tarih:** 2026-12-23

## Context
Faz 5'te bayi yalnızca görüntüleyiciydi (D-028) ve sepet koli bazındaydı. Kullanıcı kararı değişti (D-044): bayi sepetle
kendi adına sipariş verir, satış adet bazındadır, bayi kendi siparişini yalnızca Gönderildi durumundayken iptal edebilir.

Bu planda netleşenler:
- **"Kendi siparişi" (kullanıcı, 2026-12-23):** bayinin müşteri kaydına ait her sipariş; kimin girdiği önemli değil.
- **Başka müşteri adına istek → 403** (D-044). Müşteri var olsa da olmasa da aynı yanıt döner, varlığı sızmaz.
- **Bayi iskonto veremez** (varsayılan): 0'dan büyük `discountRate` → 400. Aksi halde bayi API'den kendine iskonto yazabilirdi.
- **Migration yok, yeni paket yok.** Sunucu miktarı zaten adet tutuyor.

Onaydan sonra ilk iş: bu plan `docs/faz-5B-plan.md` olarak yazılır. Görev bitince satırın başına ✅ konur.

## Görevler

| # | Görev | Katman | Dosyalar | Kim yapar | Bağımlı | Doğrulama |
|---|---|---|---|---|---|---|
| ✅ 1 | `OrderWorkflow.IsAllowed`: Dealer yalnızca `Submitted → Cancelled` (`createdByUser`'a bakılmaz; sahipliği `OrderAccess.Scope` sağlar). | Domain | `Domain/Orders/OrderWorkflow.cs`, `UnitTests/Domain/OrderWorkflowTests.cs` | Ana | — | Bütün geçiş matrisi üzerinde birim test |
| ✅ 2 | `ChangeStatusAsync`: bayiyi baştan reddeden koşul kalkar, karar `OrderWorkflow`'a kalır. Sıra: görünmüyor 404 → geçersiz geçiş 409 → yetkisiz 403. Bayi onaylanmış siparişi iptal etmek isterse açıklayıcı 403 mesajı: "Sipariş onaylandığı için iptal edemezsiniz; firmayla görüşün." | Application | `Application/Orders/OrderService.cs` | Ana | 1 | Görev 4 |
| ✅ 3 | `CreateAsync`: Dealer kabul edilir. `CustomerId` token'daki kullanıcıdan alınır; gövdede boşsa doldurulur, farklıysa 403, bayinin müşterisi yoksa 403 (hepsi doğrulamadan önce). `EnsureDiscountAllowed`: bayi sınırı 0. `CanPlaceOrders` politikasına Dealer eklenir; politika ve controller açıklamaları güncellenir. | Application + Api | `OrderCreationService.cs`, `Api/Auth/Policies.cs`, `OrdersController.cs` | Ana | — | Görev 4 |
| ✅ 4 | Entegrasyon testleri (aşağıdaki liste). D-028'i sabitleyen `Dealer_cannot_create_order` ve `PolicyTests` satırı silinmez, yeni kurala çevrilir. | Tests | `OrderCreateTests.cs`, `OrderStatusTests.cs`, `PolicyTests.cs` | backend-yazici | 2, 3 | `dotnet test` |
| ✅ 5 | Adet modeli: `OrderLine.caseCount × unitsPerCase` yerine doğrudan `quantity`; `unitsPerCase` yalnızca bilgi. `OrderTotals.caseCount` kalkar. Sepette `cases/setCases/casesOf/maxCases` → `quantity/setQuantity/quantityOf/maxQuantity` (99.999; sunucu sınırı 100.000). Rozet toplam adet, 999'dan sonra "999+". | Flutter domain/app/data | `order_line.dart`, `cart_controller.dart`, `api_order_repository.dart` | Ana | — | `order_line_test`, `cart_controller_test`, `order_api_data_test` güncellenir |
| ✅ 6 | Adet arayüzü: `CaseQuantityStepper` → `QuantityStepper` (5 hane, "Bir adet azalt/artır"), "Sepete ekle" 1 adet ekler, sepet özeti "N ürün · M adet", boş sepet metni. Koli içi ve koli fiyatı bilgi olarak kalır. | Flutter ekran | `widgets/quantity_stepper.dart`, `add_to_cart_button.dart`, `product_order_panel.dart`, `cart_screen.dart` | Ana | 5 | `order_flow_test` (2 dokunuş = 2 adet, elle 240 adet) |
| ✅ 7 | Bayiye sepet: `canPlaceOrders` bayiyi de kapsar; yeni `canSelectCustomer` (bayi hariç) `SelectedCustomerButton` ve "Müşteri seç" için kullanılır. `auth_redirect`: `/cart` açık, `/customers` kapalı kalır. | Flutter | `user_role.dart`, `app_router.dart`, `app_shell.dart`, `auth_redirect.dart`, `cart_screen.dart`, `product_order_panel.dart` | Ana | 6 | `auth_redirect_test`, `login_flow_test` |
| ✅ 8 | Bayinin müşteri kaydı yüklenemezse: `app.dart`'taki sabitleme mantığı `customer_providers.dart`'a taşınır (`findOwnCustomer` kullanılır). Sepette "Müşteri kaydınız alınamadı · Tekrar dene" çıkar. Yoksa bayi, giremediği `/customers` ekranına yönlenirdi. | Flutter | `app.dart`, `customer_providers.dart`, `cart_screen.dart` | Ana | 7 | Görev 10 |
| ✅ 9 | Sahte mod kuralları sunucuyla aynı: `order_workflow.dart` bayi geçişi; `FakeOrderRepository` bayiyi kendi müşterisiyle sınırlar (liste, detay, gönderim, iptal). Durum değişikliği hata verince sipariş yenilenir, böylece eski iptal düğmesi ekranda kalmaz. | Flutter data/app | `order_workflow.dart`, `fake_order_repository.dart`, `order_providers.dart` | Ana | 5 | `order_status_data_test` |
| ✅ 10 | Widget testleri: bayi katalog → sepet → gönder → iptal (telefon ve geniş); Onaylandı siparişte iptal düğmesi yok; bayide müşteri seçimi yok; kayıt yüklenemezse tekrar dene. `integration_test` akışı derlenir durumda kalır. | Flutter test | `test/features/orders/**`, `test/core/app_shell_test.dart`, `login_flow_test.dart` | test-yazici | 6–9 | `flutter test` |
| ✅ 11 | Analiz uyarıları (uyarı çıkmadı, ajan gerekmedi) | Flutter | — | — | 10 | `flutter analyze` temiz |
| ✅ 12 | Belgeler: D-044'e netleşen kurallar, D-039/D-040'a "D-044 ile değişti" notu; README'deki koli anlatımı; PROGRESS; CLAUDE.md §4'e "kendi siparişi" tanımı. | Docs | `docs/*`, `README.md`, `CLAUDE.md` | Ana | hepsi | — |

Sıra: 1 → 2 → 3 → 4 → 5 → … → 12, tek tek. Her ajan dönüşünde fark kontrol edilir ve commit mesajı önerilir
(ör. `feat(orders): bayi kendi adına sipariş verir ve onaydan önce iptal eder`, `feat(cart): miktar adet bazında`).
Çalışma kopyasında commit'lenmemiş belge değişiklikleri ve `appsettings.json` değişikliği var. Karışmasın diye önce bunlar için
ayrı commit önerilir: `docs: faz 5B ve 11 eklendi, geliştirme veritabanı SUAYB`.

### Görev 4 test listesi
- Bayi kendi adına sipariş verir: 201, fiyat kendi fiyatı; `customerId` göndermeden de kendi müşterisine yazılır.
- Başka müşteri (C004) ve var olmayan müşteri: ikisi de 403, aynı mesaj, kayıt oluşmaz.
- Bayi iskontosu > 0 → 400; aynı anahtar iki kez → tek sipariş (201, sonra 200).
- İptal: bayi hem kendi girdiği hem Admin'in onun adına girdiği Gönderildi siparişi iptal eder; geçmişe bayi ve not yazılır.
- `allowedTransitions`: Gönderildi'de yalnızca `Cancelled`, diğer durumlarda boş.
- Reddedilen: Gönderildi → Onaylandı 403; Taslak, Onaylandı, Hazırlanıyor, Sevk edildi → İptal 403; Teslim edildi → İptal 409.
- Başka müşterinin siparişi 404 (mevcut test korunur).

## Bitti tanımının kanıtı

| Madde | Kanıt |
|---|---|
| Bayi kendi adına sipariş veriyor | Görev 4 (201) + Görev 10 bayi akışı |
| Başka müşteri adına veremiyor | Görev 4: 403 ve kayıt sayısı 0 |
| Gönderildi durumundaki kendi siparişini iptal edebiliyor | Görev 1 birim + Görev 4 entegrasyon |
| Başka geçiş reddediliyor | Görev 1 tüm matris + Görev 4 (403/409) |
| Başkasının siparişi reddediliyor | Görev 4: 404 |
| Miktar adet bazında | Görev 5–6 testleri |

## İlgili güvenlik maddeleri (Bölüm 8)
- Nesne bazlı yetki sorguda: görünürlük `OrderAccess`, müşteri `CustomerAccess` ile; bayinin müşterisi token'dan gelir.
- Fiyat, toplam, KDV istemciden alınmaz; bayi iskontosu sunucuda reddedilir.
- Girdiler FluentValidation'dan geçer. Flutter'daki rol kontrolü yalnızca görünüm içindir.

## Doğrulama (kapanış)
1. `cd backend; dotnet build; dotnet test`
2. `/kontrol` (`flutter analyze`, `flutter test`)
3. Elle, Chrome + API: bayi girişi → 5 adet ekle → gönder → iptal et. İkinci siparişi Admin onaylasın; bayide iptal düğmesi olmamalı.
4. `docs/token-olcum.md` için kullanıcıdan `/cost` çıktısı istenir.
