# Katkı kuralları

Kurulum ve çalıştırma: [README.md](README.md). Mimari ve iş kuralları: [CLAUDE.md](CLAUDE.md). Kararların gerekçeleri: [docs/DECISIONS.md](docs/DECISIONS.md).

## Değişiklik akışı

1. `main`'den bir dal açın; bir dalda tek konu olsun.
2. Hata düzeltirken önce hatayı yakalayan testi yazın.
3. Göndermeden önce çalıştırın:
   ```
   dart format lib test tool
   flutter analyze
   flutter test
   cd backend && dotnet build && dotnet test
   ```
4. Pull request açın; CI yeşil olmadan birleştirmeyin.

Commit mesajı Türkçe ve kapsamlıdır: `feat(catalog): marka filtresi eklendi`, `fix(orders): KDV yuvarlama hatası`.

## Değişmeyen kurallar

- Yetki, fiyat ve toplam sunucuda belirlenir; istemcideki denetim yalnızca arayüz içindir.
- Ham SQL yazılmaz. Şema yalnızca yeni bir EF Core migration'ı ile değişir; uygulanmış migration düzenlenmez.
- Gizli değer, şifre ve kişisel veri commit'lenmez, loglanmaz.
- Test silinmez, atlanmaz, zayıflatılmaz.
- Yalnızca ücretsiz ve ticari kullanıma uygun lisanslı paket eklenir; gerekçesi pull request'te yazılır.
- CI eylemleri commit SHA'sına sabitlenir. APK'ya yeni izin gerekiyorsa `tool/check_apk_permissions.sh` bilerek güncellenir.

## Sürüm

Sürümü yalnızca yayın yapan kişi artırır: [docs/KURULUM.md](docs/KURULUM.md) §2.
