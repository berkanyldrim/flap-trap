# Reklamlar

Reklam ağı AdMob, eklenti [Poing Studios AdMob](https://github.com/poingstudios/godot-admob-plugin) 5.1.0. Kurallar `docs/DESIGN.md` içinde, "Gelir" başlığındadır.

- **Geçiş reklamı:** 5 maçta bir. Maç bitip oyuncu "Tekrar" ya da "Geri" dediğinde menüye dönülür, kısa bir uyarıdan sonra reklam açılır. Hazır reklam yoksa oyun beklemez, sonraki maçtan sonra yeniden denenir.
- **Ödüllü reklam:** Mağaza'daki "Reklam izle" düğmesi. Düğme yalnızca giriş yapılmışsa, sunucuda reklam birimi yazılıysa ve o günün hakkı bitmediyse görünür.
- **Sayılar:** `config/cosmetics.json` içinde `ads`: kaç maçta bir (`every`, 0 kapatır), video başına kırıntı (`reward`), 24 saatte kaç video (`day`). Dosya değişince `app/cosmetics.json` de değişir.

Şu an her yerde **Google'ın herkese açık deneme kimlikleri** var. Her oyunun reklam kimlikleri kendine aittir; başka oyununki buraya yazılmaz.

## Ödül nasıl verilir

1. Uygulama videoyu açarken oyuncunun kimliğini Google'a verir.
2. Video bitince Google, sunucunun `/admob/ssv` adresini imzalı olarak çağırır.
3. Sunucu imzayı Google'ın yayımladığı anahtarlarla, birimi `ORDEK_ADMOB_AD_UNITS` ile karşılaştırır ve ödülü deftere bir kez yazar.
4. Uygulama birkaç saniye boyunca profili yeniler ve kazancı gösterir.

Uygulamanın "izledim" demesi hiçbir şey kazandırmaz.

## Gerçek reklamlara geçiş

1. [AdMob](https://admob.google.com) hesabında **Noob Ducky için iki yeni uygulama** aç: Android ve iOS.
2. Her birinde iki reklam birimi aç: **Geçiş** ve **Ödüllü**. Ödüllü birimde *Server-side verification* alanına `https://<sunucu>/admob/ssv` yaz.
3. **Privacy & messaging** bölümünde iki uygulama için GDPR mesajı yayımla. Gizlilik sayfasının adresini ister, yani alan adından sonra yapılır. Mesaj gereken ülkelerde reklamdan önce açılır; oyuncu cevabını Ayarlar'daki "Reklam izinleri" ile değiştirir.
4. Kimlikleri `app/project.godot` dosyasına yaz:

   | Ayar | Değer |
   |---|---|
   | `admob/general/android/app_id`, `.../ios/app_id` | uygulama kimliği, `ca-app-pub-…~…` |
   | `ads/android/interstitial`, `ads/ios/interstitial` | geçiş birimi, `ca-app-pub-…/…` |
   | `ads/android/rewarded`, `ads/ios/rewarded` | ödüllü birim, `ca-app-pub-…/…` |

5. Sunucunun `.env` dosyasına ödüllü birimleri (`ORDEK_ADMOB_AD_UNITS`, Android ve iOS, virgülle) ve yayıncı kimliğini (`ORDEK_ADMOB_PUBLISHER_ID`, `pub-…`) yaz.
6. Sunucu `/app-ads.txt` dosyasını verir. Mağaza sayfasındaki geliştirici sitesinin kökünde de bulunmalıdır.
7. Kendi telefonunu AdMob'da **deneme cihazı** yap. Gerçek reklama kendin tıklamak hesabı kapattırabilir.

Dışa aktarırken kimlikler farklı hesaplara aitse hata, deneme kimliği kalmışsa uyarı çıkar. Deneme birimleri sunucudan ödül getirmez, çünkü başkasının birimidir.

## Kod

- `app/ads.gd` ne zaman yükleneceğine ve açılacağına karar verir; denemesi `app/tests/ads.gd`.
- `app/addons/admob` eklentinin dosyalarıdır, değiştirilmez. `app/addons/ads` onları dışa aktarmaya ekler. iPhone kitaplığını `app/tools/ios_plugins.sh` indirir.
- `server/internal/admob` imzayı, `server/internal/api/ads.go` çağrıyı, `store.RewardVideo` ödülü yapar.

## Henüz yok

- Reklamsız paket İnci ile satılacak; İnci satışıyla birlikte gelir.
- Reklamlar gerçek bir telefonda denenmedi.
- iPhone'da izleme izni (ATT) istenmez, bu yüzden reklamlar orada telefonun reklam kimliğini kullanamaz.
