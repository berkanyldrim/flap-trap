# iOS ve TestFlight

Mac gerekmez. `.github/workflows/ios-testflight.yml` GitHub'ın macOS makinesinde Godot'yu ve iPhone eklentilerini indirir, Xcode projesini çıkarır, arşivler, App Store Connect anahtarıyla bulutta imzalatır ve TestFlight'a yükler. Yol Pirateria ve Halı Saha Kralı ile aynıdır. Paket kimliği `com.berkanyldrim.flaptrap`, takım `956U57W269`.

En düşük sürüm **iOS 17**, çünkü giriş penceresini açan eklenti bunu ister.

## Bir kez yapılacaklar

1. **App Store Connect → Apps → +**: iOS, birincil dil Türkçe, paket kimliği `com.berkanyldrim.flaptrap`, SKU `flaptrap-ios-001`. Paket kimliği listede yoksa önce **Certificates, Identifiers & Profiles → Identifiers → +** ile açılır. App ID'de yalnızca "Sign in with Apple" işaretlenir. "Flap Trap" adı App Store'da başka bir uygulamada göründüğü için mağaza adı farklı olabilir; telefondaki ad Flap Trap kalır.
2. GitHub'da bu deponun **Settings → Secrets and variables → Actions** sayfasına Pirateria'daki üç gizli değeri ekle: `APP_STORE_CONNECT_KEY` (`.p8` dosyasının tamamı), `APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`. Anahtar hesaba aittir, oyunlar arasında ortaktır; yetkisi **Admin** olmalı.
3. App ID'de **Push Notifications** açık olmalı ([PUSH.md](PUSH.md)). Kapalıysa imza adımı hata verir.

## Çalıştırma

**Actions → iOS TestFlight → Run workflow.** Yapı numarası çalıştırma numarasıdır, sürüm adı `app/export_presets.cfg` içindeki `application/short_version` ayarıdır. Yüklenen yapı işlendikten sonra **TestFlight → Internal Testing** grubuna denemeyi yapacak kişiler eklenir. macOS dakikası özel depolarda Linux'tan pahalı sayılır.

## Google ile giriş

Google'ın sayfası telefonun kendi giriş penceresinde (`ASWebAuthenticationSession`) açılır. Google Cloud'da **iOS** türünde bir kimlik aç (paket kimliği yukarıdaki) ve iki yere yaz: `app/project.godot` içinde `noobducky/google_ios_client_id`, sunucuda `ORDEK_GOOGLE_CLIENT_IDS` (web kimliğinin yanına, virgülle).

## Apple ile giriş

Henüz yok. Sunucu, çalınmış bir belgenin yeniden kullanılmasını engelleyen tek seferlik sayıyı (nonce) ister; [GodotApplePlugins](https://github.com/xibbon/GodotApplePlugins) bunu kodunda destekliyor ama yayımlanmış sürümünde henüz yok. Sürüm çıkınca:

1. `app/tools/ios_plugins.sh` içindeki sürüm ve sağlama değiştirilir, `app/online.gd` içine `ask_apple` yazılır.
2. App ID'de "Sign in with Apple" açılır, `app/export_presets.cfg` içindeki `entitlements/additional` ayarına `com.apple.developer.applesignin` yetkisi eklenir; iş akışı yetkileri oradan alır.
3. Sunucuda `ORDEK_APPLE_CLIENT_IDS=com.berkanyldrim.flaptrap` yazılır.

TestFlight'ta iç denemeye engel değildir, **App Store'a çıkmadan önce gerekir**: Google girişi sunan uygulama buna denk bir giriş de sunmalıdır ([kural 4.8](https://developer.apple.com/app-store/review/guidelines/#login-services)).

## Notlar

- Davet linki iPhone'da uygulamayı açmaz; arkadaşın kodu elle yazar.
- Yerelde denemek için: `bash app/tools/ios_plugins.sh`, `godot --headless --path app --import`, `mkdir -p build/ios`, `godot --headless --path app --export-release iOS ../build/ios/NoobDucky.ipa`. Linux'ta Xcode projesi çıkar, `.ipa` yalnızca macOS'ta.
- İş akışı bu depoda henüz çalıştırılmadı; gizli değerleri bekliyor.
