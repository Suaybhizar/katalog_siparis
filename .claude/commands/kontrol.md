---
description: Biçimlendir, otomatik düzelt, analiz ve test çalıştır; sadece sorunları özetle
---

Şu adımları sırayla çalıştır:

1. `dart fix --apply`
2. `dart format lib test`
3. `flutter analyze`
4. `flutter test`
5. Bu oturumda `backend/` altında değişiklik yaptıysan: `cd backend && dotnet build && dotnet test`

Çıktıları tekrar yazma. Sadece şunu raporla:
- Analiz: temiz mi, değilse en fazla 5 satır (dosya:satır — sorun)
- Testler: geçen/kalan sayısı, kalan testlerin adları

Flutter analiz uyarısı varsa `analiz-duzeltici` alt ajanına devret.
