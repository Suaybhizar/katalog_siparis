# Faz 4 planı — Müşteriler ve fiyatlandırma

**Durum:** onaylandı, uygulanıyor · **Tarih:** 2026-12-17

## Context
Faz 3'te fiyat önceliği sunucuda çözülüyor (D-032, `PricePriority`, `PriceResolver`), ama müşteri, fiyat listesi ve
müşteriye özel fiyatı yönetecek uç ve ekran yok; Flutter müşteri listesi hâlâ sahte veriyle çalışıyor (`/customers` ucu yok).
Faz 4 bunları ekler. Kullanıcı kararları (2026-12-17):
- **İskonto:** sipariş satırı bazında yüzde (CLAUDE.md §10 sorusu yanıtlandı → D-035).
- **Müşteri CRUD yalnızca Admin.** Personel tümünü görür, Temsilci atanmışlarını, Bayi yalnızca kendini.
- **Flutter:** müşteri, fiyat listesi ve özel fiyat yönetim ekranlarının hepsi bu fazda.

Görev bitince satırın başına ✅ konur.

## Görevler

| # | Görev | Katman | Dosyalar | Kim yapar | Bağımlı | Doğrulama |
|---|---|---|---|---|---|---|
| ✅ 1 | Satır tutarı hesabı: `LineAmounts.Calculate(unitPrice, qty, vatRate, discountRate)` → brüt, iskonto, net, KDV; her adım 2 hane `AwayFromZero` (D-004). İskonto 0–100. | Domain | `Domain/Pricing/LineAmounts.cs`, `UnitTests/Domain/LineAmountsTests.cs` | Ana | — | birim test (yarım kuruş, %0, %100, büyük adet) |
| ✅ 2 | Migration `OrderItemDiscount`: `OrderItems.DiscountRate` (5,2), `OrderItems.LineDiscount` (18,2), ikisine kontrol kısıtı. Tek varsayılan liste indeksi Faz 1'den beri vardı; yalnızca model testiyle sabitlendi. | Infra | `OrderItem.cs`, `OrderItemConfiguration.cs`, `PriceListConfiguration.cs`, `Migrations/` | Ana | 1 | `dotnet ef migrations add`, `ModelConfigurationTests`, `DatabaseTests` |
| ✅ 3 | Nesne bazlı müşteri erişimi: `CustomerAccess.Scope(IQueryable<Customer>)` (Admin/Staff tümü, SalesRep `SalesRepUserId==userId`, Dealer `Id==CustomerId`, başka rol boş). Katalogdaki `ResolveCustomerIdAsync` mantığı (`CatalogQueryService.cs:90-108`) bununla aynı kuralı paylaşır. | Application | `Application/Customers/CustomerAccess.cs`, `CatalogQueryService.cs` | Ana | — | birim test + mevcut `CatalogTests` yeşil |
| ✅ 4 | Müşteri API: `GET /customers` (sayfalı, `q` arama, `CustomerAccess`), `GET /{id}` (erişim yoksa 404, varlık sızmaz), `POST` (`CustomerRegistrationService` üzerinden, D-024), `PUT` (rowVersion → 409), `DELETE` soft. Yazma `AdminOnly`. Validator: `PriceListId` var olmalı, `SalesRepUserId` aktif SalesRep olmalı. DTO'da bayi/temsilciye denetim alanları yok. Kişisel veri görüntüleme/değişikliği AuditLogs'a (D-024 KVKK kuralı). `GET /users?role=SalesRep` filtresi (temsilci seçici için). | Application + Api | `Application/Customers/CustomerService.cs`, `CustomerModels.cs`, `Api/Controllers/CustomersController.cs`, `UsersController.cs`, `IntegrationTests/CustomersTests.cs` | backend-yazici | 3 | 200/401/403/400/404/409; bayi başka müşteriyi göremez; temsilci atanmamışı göremez |
| ✅ 5 | Fiyat listesi API: liste CRUD (`AdminOnly` yazma, `StaffOrAdmin` okuma); `IsDefault=true` yapılınca diğerleri tek işlemde false; `ValidFrom < ValidTo`; varsayılan veya müşteriye atanmış liste silinemez (409). Kalemler: `GET /price-lists/{id}/items` (sayfalı, arama), `PUT /price-lists/{id}/items/{productId}` (upsert, fiyat > 0, en fazla 2 hane), `DELETE`. Para JSON'da metin (D-030). | Application + Api | `Application/Pricing/PriceListService.cs`, `PriceListModels.cs`, `Api/Controllers/PriceListsController.cs`, `IntegrationTests/PriceListsTests.cs` | backend-yazici | 2 | 200/401/403/400/404/409; çift varsayılan oluşmuyor |
| ✅ 6 | Müşteriye özel fiyat API: `GET /customers/{id}/prices` (sayfalı), `PUT/DELETE /customers/{id}/prices/{productId}`. Hepsi `AdminOnly` (bayi kendi fiyatını katalogda görür, D-032). Silinmiş müşteri/ürün 404. | Application + Api | `Application/Pricing/CustomerPriceService.cs`, `CustomersController.cs`, `IntegrationTests/CustomerPricesTests.cs` | backend-yazici | 4 | 200/401/403/400/404 |
| ✅ 7 | Uçtan uca fiyat önceliği: yönetim uçlarıyla kurulan veri katalog fiyatını doğru değiştiriyor (özel → müşteri listesi → varsayılan → temel; süresi dolmuş liste atlanır; özel fiyat silinince listeye düşer). | Tests | `IntegrationTests/PricingFlowTests.cs` | Ana | 5, 6 | `dotnet test` |
| ✅ 8 | Flutter müşteri verisi API'ye: `Customer` modeli genişler (code, title, vergi, iletişim, priceListId/Name, salesRep, isActive, rowVersion); DTO; sayfalı + sunucu araması; Fake repo güncellenir. Müşteri seçimi gerçek API'den. | Flutter data/app | `lib/features/customers/**` | Ana + /yeni-ozellik | 4 | `flutter test`, Chrome'da seçim |
| ✅ 9 | Yönetim kabuğu: `admin` özelliği, yalnızca Admin'e görünen "Yönetim" sekmesi/rail öğesi, `/admin/...` rotaları `auth_redirect` ile korunur. | Flutter | `lib/core/router/app_router.dart`, `app_shell.dart`, `auth_redirect.dart`, `lib/features/admin/presentation/admin_home_screen.dart` | Ana + /yeni-ozellik | 8 | redirect birim testi |
| ✅ 10 | Müşteri yönetim ekranları: liste (arama, sayfalama), form (ekle/düzenle; fiyat listesi ve temsilci seçici; 409 çakışma uyarısı), silme onayı. | Flutter | `lib/features/customers/presentation/admin/**` | Ana + /yeni-ozellik | 9 | telefon/tablet/web elle |
| ✅ 11 | Fiyat listesi ekranları: liste, form (varsayılan, geçerlilik tarihleri Europe/Istanbul ↔ UTC), kalemler (ürün arama + fiyat girişi `₺1.234,56` → kuruş int → "1234.56"). Para ayrıştırıcısı `core/formatting`'e. | Flutter | `lib/features/pricing/**`, `lib/core/formatting/money_input.dart` | Ana + /yeni-ozellik | 9 | ayrıştırıcı birim testi |
| ✅ 12 | Müşteriye özel fiyat ekranı (müşteri detayından): liste, ekle/düzenle/sil; kaynak etiketi ile katalog fiyatını gösterir. | Flutter | `lib/features/pricing/presentation/customer_prices_screen.dart` | Ana + /yeni-ozellik | 10, 11 | elle + widget test |
| ✅ 13 | Widget testleri: 10–12 ekranları (her biri ≥1), Bayi/Personel'e Yönetim görünmez. | Flutter test | `test/features/**` | test-yazici | 10–12 | `flutter test` |
| ✅ 14 | Analiz uyarıları | Flutter | — | analiz-duzeltici | 13 | `flutter analyze` temiz |
| ✅ 15 | Belgeler: D-035 (satır iskontosu), D-036 (müşteri erişim kapsamı + tek varsayılan liste); PROGRESS, README Durum, CLAUDE.md §10 sorusu yanıtlandı. | Docs | `docs/*`, `README.md`, `CLAUDE.md` | Ana | hepsi | — |

Sıra: 1 → 2 → 3 → 4 → 5 → 6 → 7 → 8 → … → 15. Ajanlar tek tek; her dönüşte diff kontrol, commit mesajı önerisi
(ör. `feat(pricing): satır iskontosu ve tutar hesabı`, `feat(customers): müşteri API'si ve nesne bazlı erişim`).

**Faz 5'e kalan:** iskontoyu kim, en fazla yüzde kaç verebilir (rol bazlı üst sınır) — Faz 5 başında sorulacak.
Sipariş satırında `LineAmounts` kullanımı Faz 5'te.

## Yeniden kullanılacaklar
- `CustomerRegistrationService` + `CustomerInputValidator` (`Application/Customers/`) — ekleme ve geri getirme (D-024).
- `PricePriority`, `PriceResolver` (`Application/Pricing/`) — fiyat çözümü değişmez.
- `UserService`/`UsersController` kalıbı: sayfalama (`PagedResult`, `Paging`), rowVersion → 409, `CreatedAtAction`.
- `Policies.AdminOnly`, `StaffOrAdmin`; `ICurrentUser`; `MoneyJsonConverter`.
- Flutter: `turkish_text.dart` (arama), `core/formatting` (para), `api_error.dart` (ProblemDetails mesajı).

## Bitti tanımı kanıtı
"Fiyat önceliği birim testleriyle kanıtlandı":
- `PricePriorityTests` (mevcut) + `LineAmountsTests` (yeni) birim; `PriceResolverTests` + `PricingFlowTests` entegrasyon.
- `dotnet build`, `dotnet test`, `flutter analyze`, `flutter test` yeşil; Chrome'da Admin ile müşteri/özel fiyat girip katalogda fiyat kaynağının değiştiği elle görülür.

## Bölüm 8 güvenlik maddeleri (bu faz)
- Her uçta `[Authorize]` + politika; nesne bazlı yetki sorguda (`CustomerAccess`); bayi/temsilci yabancı müşteriyi göremez (testli).
- Flutter'daki Yönetim gizlemesi yalnızca arayüz; sunucu 403 döner (testli).
- DTO'lar yalnızca izinli alanlar; FluentValidation; ham SQL yok.
- `pageSize` ≤ 100 tüm yeni listelerde.
- Fiyat istemciden yalnızca yönetici yönetim ucunda alınır; sipariş toplamına girmez.
- KVKK: müşteri kişisel verisi değişikliği AuditLogs'a (değer değil, dolu/boş), loglarda VKN/telefon yok.
- `dotnet list package --vulnerable` (yeni paket eklenmeyecek).

## Doğrulama
`cd backend && dotnet build && dotnet test`; `flutter analyze && flutter test`;
`dotnet run --project src/KatalogSiparis.Api` + `flutter run -d chrome --dart-define=API_BASE_URL=https://localhost:7001/api/v1`
ile Admin, Temsilci, Bayi hesaplarıyla müşteri listesi ve Yönetim sekmesinin görünürlüğü denenir.
Kapanışta kullanıcıdan `/cost` çıktısı istenir (`docs/token-olcum.md`).
