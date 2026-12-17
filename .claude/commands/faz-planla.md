---
description: Bir fazı görevlere böler, her görevi uygun modele/ajana atar ve sırayla uygular
argument-hint: <faz-numarasi>
---

Faz $ARGUMENTS için çalış.

## 1. Bağlamı topla (az oku)
- CLAUDE.md §6'daki faz satırı ve "Bitti tanımı".
- `docs/PROGRESS.md`'nin sadece üstteki durum ve "sıradaki adım" kısmı.
- Bu fazla ilgili `docs/DECISIONS.md` kararları (başlıklara göre ara, tamamını okuma).
- Mevcut kodda sadece bu fazın dokunacağı klasörlerin dosya listesi.
- CLAUDE.md §10'da bu faza ait açık soru varsa, plana geçmeden önce kullanıcıya sor.

## 2. Planı yaz: `docs/faz-$ARGUMENTS-plan.md`
Görev tablosu:

| # | Görev | Katman | Dosyalar | Kim yapar | Bağımlı olduğu görev | Doğrulama |

"Kim yapar" kuralları:
- **Ana oturum:** domain modeli ve iş kuralları, fiyat/KDV hesabı, durum makinesi, nesne bazlı yetki kuralları, migration, mimari kararlar.
- **backend-yazici:** DTO, CRUD komut/sorgu, validator, controller, EF konfigürasyonu, bunların testleri. Görev tanımına gerekli iş kuralını ve yetki kuralını açıkça yaz.
- **Ana oturum + /yeni-ozellik:** Flutter ekranları ve sağlayıcıları.
- **test-yazici:** Flutter widget testleri.
- **analiz-duzeltici:** lint ve analiz uyarıları.

Planın sonuna: fazın Bitti tanımı maddelerini nasıl kanıtlayacağın ve bu fazla ilgili Bölüm 8 güvenlik maddeleri.

Planı kullanıcıya en fazla 15 satırlık özetle göster ve onay bekle.

## 3. Uygula (onaydan sonra)
- Görevleri bağımlılık sırasıyla, **tek tek** çalıştır: önce domain ve migration, sonra backend-yazici görevleri, sonra Flutter. İki ajanı aynı dosyalarda aynı anda çalıştırma.
- Her ajan dönüşünde sonucu kontrol et; açık nokta bildirdiyse karar ver veya kullanıcıya sor.
- Her görev bitince plan dosyasındaki satırı işaretle (✅) ve kısa bir commit mesajı öner.

## 4. Kapanış
- `/kontrol` adımları ve backend değiştiyse `dotnet build` + `dotnet test`.
- Bitti tanımı maddelerini tek tek işaretle.
- `docs/PROGRESS.md`, `docs/DECISIONS.md` (yeni karar varsa) ve README Durum listesini güncelle.
- `docs/token-olcum.md` tablosuna bu fazın satırını eklemesi için kullanıcıya `/cost` çıktısını sor.
