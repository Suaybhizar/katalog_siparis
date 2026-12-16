# İlerleme

Her oturumun sonunda güncellenir. Kurallar ve faz tanımları: [CLAUDE.md](../CLAUDE.md) §6.
Kararlar ve gerekçeleri: [DECISIONS.md](DECISIONS.md).

**Son güncelleme:** 2026-12-16 · **Şu anki faz:** 0 tamamlandı → sıradaki **Faz 1**

## Faz durumu

| Faz | İçerik | Durum |
|---|---|---|
| 0 | Hazırlık, durum raporu, belgeler | ✅ Tamamlandı (2026-12-16) |
| 1 | Backend iskeleti, DbContext, migration, seed, `/health` | ⏳ Sıradaki |
| 2 | Kimlik doğrulama, JWT + refresh token, roller | — |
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
| `API_BASE_URL` varsayılanı | `http://localhost:5000/api/v1` | `https://localhost:7001/api/v1` | Faz 1 (backend portu belli olunca) |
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

## Açık sorular (ilgili fazda sorulacak)
- Stok takibi yapılacak mı? Stok yoksa sipariş engellenecek mi? (Faz 5)
- Minimum sipariş tutarı veya koli zorunluluğu? (Faz 5)
- İskonto satır bazında mı, sipariş bazında mı? (Faz 4)
- Bayiler kendileri mi sipariş verecek? (Faz 2)
- Sipariş bildirimi e-posta/WhatsApp ile olacak mı? (Faz 5)
- Mevcut ürün listesinin Excel sütunları? (Faz 6)

## Sıradaki adım
**Faz 1:** `backend/` altında .NET 10 çözümü (Domain, Application, Infrastructure, Api + iki test projesi), DbContext ve tablolar, ilk migration, seed, `/health`, Swagger. Başlamadan önce ayrıntılı plan onaylatılacak.
