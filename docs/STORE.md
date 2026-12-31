# İnci satışı

İnci, Google Play ve App Store'da gerçek parayla satılır. Kurallar `docs/DESIGN.md` içinde, "Gelir" başlığındadır. Kod hazırdır; aşağıdaki hesap işleri bitmeden düğme "İnci satışı yakında" der ve kimseden para alınmaz.

## Ürünler

İki mağazada da aynı kimlikle açılır. Kaç İnci verdiği `config/cosmetics.json` içindeki `packs` listesinde, fiyatı mağazada durur; uygulama fiyatı mağazadan okur.

| Ürün kimliği | Adı | Fiyat |
|---|---|---|
| `pearls_100` | 100 İnci | 29,99 ₺ |
| `pearls_250` | 250 İnci | 69,99 ₺ |
| `pearls_550` | 550 İnci | 139,99 ₺ |
| `pearls_1200` | 1200 İnci | 279,99 ₺ |

Kimlik mağazada bir kez kullanılır, sonradan değiştirilemez ve silinse de yeniden açılamaz. İnci sayısını değiştirmek için yeni kimlik aç.

Reklamsız paket mağaza ürünü değildir: 300 İnci ile oyunun içinde alınır (`ads.free`).

## Google Play

1. Play Console'da ödeme profili (satıcı hesabı) açık olmalı. Pirateria ile aynı geliştirici hesabıysa hazırdır.
2. Ürün sayfası ancak ödeme eklentisi olan bir sürüm yüklenince açılır: **Test and release → Internal testing** bölümüne bir AAB yükle.
3. **Monetize with Play → Products → One-time products** altında dört ürünü aç, fiyatını yaz, **etkinleştir**. "Multi-quantity" kapalı kalsın: sunucu her ödemeye bir paket yazar.
4. Sunucunun ödemeyi sorabilmesi için bir servis hesabı gerekir. Flap Trap'e ayrı bir tane aç: **Users and permissions** altında ona yalnızca Flap Trap için *View financial data* ve *Manage orders and subscriptions* izinlerini ver. Yetkinin işlemesi bir günü bulabilir.
5. İşleten, hesabın JSON anahtarını sunucuya kendi bilgisayarından, PowerShell ile koyar:

   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("<dosyanın tam yolu>")) | ssh ubuntu@<sunucu> "sudo bash /opt/flaptrap/deploy/push-key.sh play"
   ```

   Sunucu yeniden başlar, süren maçlar biter. Dosya yanlışsa eski ayarlar geri gelir.
6. **Settings → License testing** listesine kendi Gmail adresini ekle: denemede para çekilmez.

## App Store

1. App Store Connect'te **Business** bölümünde *Paid Apps* sözleşmesi, banka ve vergi bilgileri tamam olmalı. Hesap başınadır.
2. Uygulamanın **In-App Purchases** sayfasında dört ürünü **Consumable** türünde aç. Her birine Türkçe ad, fiyat ve mağaza ekranının bir resmi gerekir. İlk ürünler uygulamanın bir sürümüyle birlikte incelemeye gönderilir.
3. **Users and Access → Integrations → In-App Purchase** altında Flap Trap'e ayrı bir anahtar aç. `.p8` dosyası yalnızca bir kez indirilebilir. Sunucuya yukarıdaki komutla konur; sondaki `play` yerine `iap <Key ID> <Issuer ID>` yazılır.
4. TestFlight'ta ödeme penceresi açılır ama para çekilmez.

Dosya bozuksa sunucu açılmaz ve nedenini yazar. Key ID ya da Issuer ID yanlışsa açılır ama satın almalar onaylanmaz: `docker compose logs flaptrap-api` mağazanın cevabını yazar.

## Nasıl çalışır

1. Uygulama ödemeyi, oyuncunun hesabından türetilen bir kimlikle (`account`) başlatır.
2. Ödenince mağazanın verdiği kanıtı sunucuya yollar: `POST /v1/purchases`.
3. Sunucu mağazaya sorar: gerçek mi, ödenmiş mi, bu ürün mü, bu oyuncu için mi. Hepsi tamamsa İnci'yi deftere bir kez yazar.
4. Uygulama ancak bundan sonra ödemeyi mağazada kapatır. Arada bağlantı koparsa ödeme mağazada açık kalır ve oyun her açıldığında yeniden sunulur.
5. Sunucu 6 saatte bir iadeleri sorar ve İnci'yi geri düşer.

TestFlight ve lisans denemelerinin bedava ödemeleri de İnci verir, çünkü Apple'ın inceleme ekibi aynı sunucuyu kullanır. Bu yüzden TestFlight'a yalnızca tanıdığın kişileri ekle, herkese açık link verme.

## Kod

- `app/till.gd` iki mağazayla konuşur, `app/online.gd` sunucuya sorar (`_claim`), `app/menu.gd` rafı çizer. Denemesi `app/tests/till.gd`.
- `app/addons/GodotGooglePlayBilling` [eklentinin](https://github.com/godot-sdk-integrations/godot-google-play-billing) 3.3.0 sürümüdür, değiştirilmez. Billing Library 9.1 içerir; Google bu sürümü [31 Ağustos 2028'e kadar](https://developer.android.com/google/play/billing/deprecation-faq) kabul ediyor. iPhone'unkini `app/tools/ios_plugins.sh` indirir.
- `server/internal/purchase` mağazalara sorar, `store.Credit` ve `store.Refund` deftere yazar.

## Henüz denenmedi

Gerçek telefonda, gerçek mağazayla hiçbir ödeme yapılmadı; bunun için yukarıdaki ürünler gerekiyor. Yayından önce iki telefonda da şunlar denenmeli: alma, vazgeçme, ödeme sırasında uygulamayı kapatma ve iade.
