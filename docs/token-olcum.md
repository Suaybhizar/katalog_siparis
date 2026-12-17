# Token ölçümü

Amaç: tasarruf paketinin gerçekten ne kadar kazandırdığını ölçmek.

## Yöntem
1. Aynı büyüklükte iki görev seç (ör. "müşteriler listesi ekranı" ve "sipariş geçmişi ekranı").
2. Birinci görevi paket olmadan yap: `.claude` klasörünü geçici olarak `.claude_off` yap, CLAUDE.md'yi kenara al.
3. İkinci görevi paketle yap.
4. Her görevin başında yeni oturum aç (`/clear`), sonunda `/cost` ve `/context` çıktısını buraya yaz.
   Abonelikle kullanıyorsan kullanım limit yüzdesindeki değişimi de not al.

## Kayıt

| Tarih | Görev | Paket | Mesaj sayısı | Token / maliyet | Limit değişimi | Sonuç çalıştı mı? |
|---|---|---|---|---|---|---|
|  |  | Yok |  |  |  |  |
|  |  | Var |  |  |  |  |

Tasarruf % = (Paketsiz − Paketli) / Paketsiz × 100
