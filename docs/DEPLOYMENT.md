# Canlıya alma

Bu belge hazırlıktır; **canlı kurulum henüz yapılmadı** ve aşağıdaki tünel adımları denenmedi. Fiyat ve sınırlar 2026-12-29'da resmi sayfalardan alındı; kurmadan önce yeniden kontrol edin.

## Öneri

Şirkette sürekli açık bir Windows bilgisayar + **SQL Server Express** + **Tailscale Funnel**. Ücretsizdir, alan adı almak gerekmez, veri şirkette kalır. Karşılığında bilgisayarın açık kalması, güncellenmesi ve yedeklenmesi sizin işinizdir; elektrik veya internet kesilirse sistem durur (telefondaki çevrimdışı katalog ve sipariş kuyruğu bu sürede çalışır).

| Seçenek | Ücretsiz sınırlar | Bu proje için sorun |
|---|---|---|
| **Kendi bilgisayarınız + Tailscale Funnel** | `*.ts.net` adresi ve HTTPS; 443, 8443 ve 10000 portları; değiştirilemeyen bant genişliği sınırı | Ücretsiz planın şirket kullanımına uygunluğunu güncel koşullardan doğrulayın |
| Kendi bilgisayarınız + Cloudflare Tunnel | Tünel ücretsiz | Cloudflare'de kayıtlı bir **alan adı** ister (yıllık ücret). Trafik Cloudflare'de çözülür |
| Azure App Service F1 + Azure SQL ücretsiz teklif | F1: günde 60 dk CPU, 1 GB disk, özel alan adı yok. SQL: ayda 100.000 vCore saniyesi, 32 GB | Microsoft F1'i üretim için desteklemiyor, SLA yok. Sınır dolunca veritabanı ay sonuna kadar durabilir; "aşımda ücretlendir" seçilirse fatura çıkar. **Deneme ve CV gösterimi için uygun** |
| Oracle Cloud Always Free (Ampere A1) | 2 OCPU, 12 GB; boş kalan sunucu geri alınabilir | SQL Server ARM işlemcide çalışmaz |

**SQL Server Developer sürümü (`SUAYB`) canlıda kullanılamaz:** lisansı yalnızca geliştirme ve test içindir. Express 2025 ücretsizdir ve üretimde kullanılabilir: veritabanı başına 50 GB, 1.410 MB önbellek, 4 çekirdek. Bu projenin deneme verisi (5.000 ürün, 20.000 sipariş) için fazlasıyla yeter.

**KVKK:** Yurt dışındaki bir bulutta müşteri verisi tutmak yurt dışına aktarım kurallarına girebilir. Bulut seçerseniz önce hukuki görüş alın.

## Kurulum adımları (kendi bilgisayarınız)

1. SQL Server Express ve .NET 10 ASP.NET Core çalışma zamanını kurun.
2. Derleyin:
   ```powershell
   flutter build web --release --csp --no-web-resources-cdn --dart-define=API_BASE_URL=https://<adres>/api/v1
   dotnet publish backend/src/KatalogSiparis.Api -c Release -o D:\katalog\api
   Copy-Item build\web D:\katalog\web -Recurse
   ```
3. Ayarları **ortam değişkeni** olarak verin (dosyaya şifre yazmayın):

   | Değişken | Değer |
   |---|---|
   | `ASPNETCORE_ENVIRONMENT` | `Production` |
   | `ASPNETCORE_URLS` | `http://127.0.0.1:5000` (dışarıya yalnızca tünel açılır) |
   | `ConnectionStrings__Default` | `Server=.\SQLEXPRESS;Database=KatalogSiparis;Trusted_Connection=True;Encrypt=True;TrustServerCertificate=True` (`TrustServerCertificate` yalnızca SQL Server aynı bilgisayardaysa kabul edilir) |
   | `Jwt__Key` | En az 32 karakter, rastgele; geliştirmedekinden farklı |
   | `AllowedHosts` | `<adres>` (`https://` olmadan) |
   | `Images__PublicBaseUrl` | `https://<adres>` |
   | `Images__RootPath` | `D:\katalog\gorseller` |
   | `Web__RootPath` | `D:\katalog\web` |
   | `Proxy__KnownProxies__0` | `127.0.0.1` |

   Bağlantı dizesi, `AllowedHosts` veya `Images__PublicBaseUrl` eksikse ya da veritabanı bağlantısı şifresizse uygulama açılmaz. Web, API ile aynı adresten sunulur; oturum çerezi bunu gerektirir (D-054).
4. İlk yöneticiyi oluşturun. Komut veritabanını da kurar, şifreyi gizli sorar, yönetici varsa reddeder:
   ```powershell
   cd D:\katalog\api
   .\KatalogSiparis.Api.exe create-admin --email <e-posta> --name "<ad soyad>"
   ```
5. API'nin çalışacağı hesaba en az yetkiyi verin. Hesap veriyi okur ve yazar, tablo yapısını değiştiremez:
   ```powershell
   pwsh backend/scripts/app-login.ps1 -Server .\SQLEXPRESS -Login 'NT AUTHORITY\LOCAL SERVICE'
   ```
6. `KatalogSiparis.Api.exe`'yi Görev Zamanlayıcı ile **bu hesapla**, "bilgisayar başlarken" çalıştırın (başlangıç klasörü `D:\katalog\api`). Hesap `D:\katalog\gorseller` ve log klasörüne yazabilmelidir. API tek örnek çalıştırılmalıdır.
7. Tüneli açın: `tailscale funnel --bg 5000`.
8. Kontrol edin: `https://<adres>/health` "Healthy" der; giriş, sayfa yenileme ve görseller çalışır; denetim kaydında gerçek istemci IP'si görünür (`127.0.0.1` görünüyorsa proxy ayarı yanlıştır).

## Yedekleme

```powershell
pwsh backend/scripts/backup.ps1 -Server .\SQLEXPRESS -Folder D:\Yedek -ImageFolder D:\katalog\gorseller
pwsh backend/scripts/restore-test.ps1 -Server .\SQLEXPRESS -BackupFile D:\Yedek\<dosya>.bak
```

- Birincisini her gece Görev Zamanlayıcı ile çalıştırın. Yedeği alır, doğrular, 30 günden eskileri siler.
- İkincisini ayda bir elle çalıştırın. Yedeği `_RestoreTest` adıyla yükleyip bütünlüğünü ve satır sayılarını kontrol eder; asıl veritabanına dokunmaz.
- `D:\Yedek` kişisel veri içerir: klasör iznini daraltın, bir kopyayı şifreli harici diskte tutun.
- Yedek klasörüne SQL Server hizmet hesabı yazabilmelidir.

**Gerçek geri yükleme:** API'yi durdurun, bozuk veritabanının da yedeğini alın, SSMS → Restore Database ile `.bak` dosyasını yükleyin, görselleri zip'ten açın, API'yi başlatın.

## Güncelleme

Sunucu, uygulamanın yeni sürümü yayınlanmadan **önce** güncellenir. Uygulamadaki güncelleme düğmesi sunucuya dokunmaz.

1. Yedek alın.
2. API'yi durdurun, yeni `publish` ve `build/web` çıktısını kopyalayın.
3. Veritabanını SQL Server yöneticisi olan hesapla güncelleyin; API hesabının buna yetkisi yoktur. Yeni migration yoksa bir şey değişmez:
   ```powershell
   cd D:\katalog\api
   .\KatalogSiparis.Api.exe migrate
   ```
   Sonra `app-login.ps1` betiğini yeniden çalıştırın.
4. API'yi başlatın; `/health` ve giriş kontrolü yapın.

## Performans ölçümü

2026-12-29, geliştirme bilgisayarı (8 GB RAM), LocalDB, 5.030 ürün, 20.001 sipariş, 100.001 satır. İlk istekten sonraki süreler:

| İstek | Süre |
|---|---|
| Ürün ve sipariş listesi, arama | 10–70 ms |
| Sipariş listesi, 900. sayfa | 450–500 ms |
| Bir yıllık raporlar | 20–180 ms |
| 5.030 ürünlük Excel | 0,9 sn |
| 66 günlük sipariş Excel'i (yaklaşık 19.000 satır) | 1,6 sn; en yüksek bellek 338 MB |

Listelerde sorgu sayısı kayıt sayısıyla artmaz (`QueryCountTests`).

## Kaynaklar

- [Azure SQL ücretsiz teklif](https://learn.microsoft.com/en-us/azure/azure-sql/database/free-offer?view=azuresql) · [Azure sınırları](https://learn.microsoft.com/en-us/azure/azure-resource-manager/management/azure-subscription-service-limits) · [App Service fiyatları](https://azure.microsoft.com/en-us/pricing/details/app-service/linux/)
- [Oracle Always Free](https://docs.oracle.com/en-us/iaas/Content/FreeTier/freetier_topic-Always_Free_Resources.htm)
- [Cloudflare Tunnel](https://developers.cloudflare.com/tunnel/) · [Tailscale Funnel](https://tailscale.com/docs/features/tailscale-funnel)
- [SQL Server 2025 yenilikleri](https://learn.microsoft.com/en-us/sql/sql-server/what-s-new-in-sql-server-2025?view=sql-server-ver17) · [SQL Server 2025 sürümleri (PDF)](https://cdn-dynmedia-1.microsoft.com/is/content/microsoftcorp//microsoft/bade/documents/products-and-services/en-us/owned-and-operated/SQL-Server-2025-Editions.pdf)
