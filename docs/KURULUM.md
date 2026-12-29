# Uygulamayı telefona ve tablete kurma

Uygulama Google Play'de yayınlanmaz; imzalı APK dosyası elden kurulur. iPhone, iPad ve bilgisayardan web sürümü kullanılır.

## 1. İmza anahtarı (bir kez)

Anahtar proje klasörünün **dışında** dursun. PowerShell'de:

```powershell
New-Item -ItemType Directory -Force "$HOME\anahtarlar"
& "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -v -keystore "$HOME\anahtarlar\katalog-siparis.jks" -alias katalog -keyalg RSA -keysize 4096 -validity 10000
```

Sorulan şifreyi siz belirleyin. Sonra `android/key.properties` dosyasını oluşturun (git'e girmez; yolda `/` kullanın):

```properties
storeFile=C:/Users/<kullanici>/anahtarlar/katalog-siparis.jks
storePassword=<şifre>
keyAlias=katalog
keyPassword=<şifre>
```

> **Anahtarı ve şifresini en az iki ayrı yerde yedekleyin.** Kaybolursa kurulu uygulamalar güncellenemez: herkesin uygulamayı kaldırıp yeniden kurması gerekir. Başkasının eline geçerse sizin adınıza güncelleme imzalayabilir.

## 2. APK derleme

Her yeni sürümde önce `pubspec.yaml` içindeki `version` artırılır (`0.10.0+1` → `0.10.1+2`). `+` işaretinden sonraki sayı büyümezse telefon güncellemeyi kabul etmez.

```powershell
flutter build apk --release --dart-define=API_BASE_URL=https://<sunucu-adresi>/api/v1
```

Dosya: `build/app/outputs/flutter-apk/app-release.apk` (yaklaşık 75 MB, bütün cihazlar için). `--split-per-abi` eklenirse işlemciye göre daha küçük dosyalar çıkar; güncel telefonlara `arm64-v8a` olan kurulur.

Adres verilmezse veya `https` değilse uygulama açılmaz. İmzayı kontrol etmek için:

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\build-tools\36.0.0\apksigner.bat" verify --print-certs build\app\outputs\flutter-apk\app-release.apk
```

## 3. Cihaza kurma

1. APK'yı USB kablo, e-posta veya bulut klasörüyle cihaza aktarın.
2. Dosyaya dokunun. Android bir kez "bu kaynaktan yüklemeye izin ver" diye sorar; izin verip geri dönün.
3. **Yükle**'ye dokunun. Play Protect uyarı gösterebilir; dosyayı size bu şirket verdiyse devam edin.
4. Uygulamayı açıp yöneticinin verdiği e-posta ve şifreyle girin.
5. Kurulumdan sonra yükleme iznini kapatabilirsiniz.

USB hata ayıklama açık bir cihaza bilgisayardan: `flutter install --release`.

**Güncelleme:** yeni APK aynı şekilde eskisinin üstüne kurulur; oturum ve bekleyen siparişler kalır.

**Kaldırma:** önce Siparişler → Bekleyen siparişler ekranının boş olduğuna bakın. Kaldırınca gönderilmemiş siparişler silinir.

**Eski deneme sürümü** (`com.sirketadi.katalog_siparis`) ayrı bir uygulama sayılır. Bekleyen siparişlerini gönderin, sonra onu kaldırın.

## 4. Google geliştirici doğrulaması (2027)

Google, sertifikalı Android cihazlarda uygulamaların doğrulanmış bir geliştiriciye kayıtlı olmasını istemeye başladı. İlk aşama 30 Eylül 2026'da Brezilya, Endonezya, Singapur ve Tayland'da; genele yayılması 2027 için planlanıyor. Elden kurulan APK'ları da etkileyebilir.

- Kapalı bir gruba dağıtanlar için **ücretsiz** sınırlı dağıtım hesabı var; Google'ın son belgelerine göre en fazla 50 cihaz.
- Kayıtsız uygulama `adb` ile veya cihazdaki gelişmiş kurulum akışıyla yine kurulabilir.
- Türkiye için tarih duyurulunca paket adını (`com.suaybhizar.katalogsiparis`) ve imza anahtarının SHA-256 değerini kaydettirin. Koşullar değişebilir; önce resmi sayfaya bakın.

Kaynaklar (2026-12-29'da bakıldı): [Android geliştirici doğrulaması SSS](https://developer.android.com/developer-verification/guides/faq), [Android Developer Console yardımı](https://support.google.com/android-developer-console/answer/16561738).
