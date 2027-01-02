# Uygulamayı telefona ve tablete kurma

Uygulama Google Play'de yayınlanmaz. İlk kurulum imzalı APK ile elden yapılır, sonraki sürümler uygulamanın içinden kurulur. iPhone, iPad ve bilgisayardan web sürümü kullanılır.

## 1. Otomatik yayını kurma (bir kez)

Önce sunucu hazır olmalı ([DEPLOYMENT.md](DEPLOYMENT.md)); adresi yoksa sürüm çıkmaz. Proje klasöründe PowerShell 7'de:

```powershell
pwsh tool/setup_release_signing.ps1
```

Betik sırayla şunları yapar:
1. İmza anahtarını proje **dışında** üretir (`anahtarlar\katalog-siparis.p12`); şifreyi siz belirlersiniz.
2. Herkese açık `katalog-siparis-surumler` deposunu onayınızla oluşturur. İçinde kod olmaz; kod deposu gizli yapılsa da güncelleme çalışır.
3. Yalnızca o depoya yazabilen bir GitHub belirteci ister (en fazla 1 yıl; bitince betiği yeniden çalıştırın).
4. Anahtarı, şifreyi ve belirteci GitHub'a şifreli olarak, sunucu adresini değişken olarak kaydeder.

> **Anahtarı ve şifresini en az iki ayrı yerde yedekleyin.** GitHub'a yüklenen kopya geri indirilemez. Anahtar kaybolursa kurulu uygulamalar güncellenemez: herkesin uygulamayı kaldırıp yeniden kurması gerekir. Başkasının eline geçerse sizin adınıza güncelleme imzalayabilir.

GitHub hesabınızda iki adımlı doğrulamayı açın: hesabı ele geçiren kişi güncelleme yayınlayabilir.

## 2. Yeni sürüm çıkarma

1. Kullanıcının göreceği değişiklikleri `CHANGELOG.md` içinde "Yayımlanmadı" başlığının altına `- ` ile yazın; uygulamadaki "Yenilikler" listesi budur.
2. Sunucuda değişiklik varsa **önce sunucuyu** güncelleyin.
3. Sürümü artırıp gönderin:
   ```powershell
   dart run tool/bump_version.dart 0.13.0
   git commit -am "chore(release): 0.13.0"
   git push
   ```

Testler geçerse CI imzalı APK'yı yayınlar (yaklaşık yarım saat). Sürüm artmadıysa veya bir ayar eksikse yayın atlanır; nedeni Actions sayfasında yazar. Yayından sonra kullanıcılar **Uygulama güncelle → Güncellemeleri kontrol et** ile kurar.

Hatalı sürüm geri alınamaz (Android eski sürümü kabul etmez): düzeltip daha büyük numarayla yeni sürüm çıkarın.

## 3. Cihaza kurma

1. İlk kurulumda cihazın tarayıcısından `https://github.com/Suaybhizar/katalog-siparis-surumler/releases/latest` adresini açıp `katalog-siparis.apk` dosyasını indirin.
2. Dosyaya dokunun. Android bir kez "bu kaynaktan yüklemeye izin ver" diye sorar; izin verip geri dönün.
3. **Yükle**'ye dokunun. Play Protect “uygulamayı tara” diye sorabilir: taramayı kabul edebilir veya ayrıntıları açıp taramadan kurabilirsiniz. Yalnızca bu adresten indirdiğiniz dosyada devam edin.
4. Uygulamayı açıp yöneticinin verdiği e-posta ve şifreyle girin.
5. Kurulumdan sonra tarayıcının yükleme iznini kapatabilirsiniz.

**Güncelleme:** sağ üstteki hesap menüsü → **Uygulama güncelle** → **Güncellemeleri kontrol et** → **İndir ve kur**. İlk seferde Android, uygulamaya yükleme izni ister. Oturum ve bekleyen siparişler kalır. 0.12.0'dan eski sürümlerde bu düğme yoktur; 0.12.0 elden kurulur.

"Paketin imzası bu uygulamayla aynı değil" yazarsa kurulu uygulama başka bir anahtarla imzalanmıştır: bekleyen siparişleri gönderin, uygulamayı kaldırın ve 1. adımdan kurun. Bunu beklemiyorsanız kurmayın, yöneticiye haber verin.

**Kaldırma:** önce Siparişler → Bekleyen siparişler ekranının boş olduğuna bakın. Kaldırınca gönderilmemiş siparişler silinir.

**Eski deneme sürümü** (`com.sirketadi.katalog_siparis`) ayrı bir uygulama sayılır. Bekleyen siparişlerini gönderin, sonra onu kaldırın.

## 4. Google geliştirici doğrulaması (2027)

Google, sertifikalı Android cihazlarda uygulamaların doğrulanmış bir geliştiriciye kayıtlı olmasını istemeye başladı. İlk aşama 30 Eylül 2026'da Brezilya, Endonezya, Singapur ve Tayland'da; genele yayılması 2027 için planlanıyor. Elden kurulan APK'ları da etkileyebilir.

- Kapalı bir gruba dağıtanlar için **ücretsiz** sınırlı dağıtım hesabı var; Google'ın son belgelerine göre en fazla 50 cihaz.
- Kayıtsız uygulama `adb` ile veya cihazdaki gelişmiş kurulum akışıyla yine kurulabilir.
- Türkiye için tarih duyurulunca paket adını (`com.suaybhizar.katalogsiparis`) ve imza anahtarının SHA-256 değerini kaydettirin. Koşullar değişebilir; önce resmi sayfaya bakın.

Kaynaklar (2026-12-29'da bakıldı): [Android geliştirici doğrulaması SSS](https://developer.android.com/developer-verification/guides/faq), [Android Developer Console yardımı](https://support.google.com/android-developer-console/answer/16561738).
