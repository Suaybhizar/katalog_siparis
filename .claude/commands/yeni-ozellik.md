---
description: Yeni bir Flutter özelliğini proje mimarisine göre adım adım ekler
argument-hint: <ozellik-adi> <kisa aciklama>
---

Yeni özellik: $ARGUMENTS

1. Plan: Sadece `lib/core/` ve en yakın benzer özelliğin klasörünü oku. Değişecek dosyaları liste halinde yaz (en fazla 10 satır). Büyük bir görevse planı onaylat, değilse devam et.
2. Kod: `lib/features/<ozellik>/` altında domain → data (Fake repository) → application → presentation sırasıyla yaz. Ekran `LayoutBuilder` ile telefon/tablet/geniş ekranda çalışsın.
3. Gerekirse `lib/core/router/app_router.dart` dosyasına rotayı ekle.
4. Widget testini `test-yazici` alt ajanına devret.
5. `/kontrol` adımlarını uygula.
6. `docs/PROGRESS.md` ve README'deki Durum listesine kısa birer satır ekle.
7. Sonunda kısa özet: değişen dosyalar ve önemli kararın tek cümlelik nedeni. Commit mesajı öner.
