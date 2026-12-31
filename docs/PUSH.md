# Bildirimler

Hangi durumda bildirim gittiği [DESIGN.md](DESIGN.md) içinde, "Bildirimler" başlığındadır. Sunucu Android'e Firebase üzerinden, iPhone'a doğrudan Apple üzerinden gönderir. Anahtarlar yazılana kadar oyun bildirimsiz çalışır.

## Android

1. [Firebase](https://console.firebase.google.com) içinde Flap Trap için bir proje aç (Analytics gerekmez).
2. **Add app → Android**, paket adı `com.berkanyldrim.noobducky`. İndirilen `google-services.json` dosyası `app/` klasörüne konur ve depoya eklenir; içinde gizli bilgi yoktur.
3. **Project settings → Service accounts → Generate new private key.** Bu dosya **gizlidir**, depoya konmaz. Sunucuda `deploy/.env` içine yazılır: `ORDEK_FCM_KEY=` ve ardından `base64 -w0 dosya.json` çıktısı.
4. Yeni APK çıkar. `google-services.json` yoksa dışa aktarma uyarı verir.

## iPhone

1. [Identifiers](https://developer.apple.com/account/resources/identifiers/list) sayfasında `com.berkanyldrim.flaptrap` için **Push Notifications** açılır.
2. [Keys](https://developer.apple.com/account/resources/authkeys/list) sayfasında **Apple Push Notifications service (APNs)** yetkili bir anahtar gerekir. Anahtar takıma aittir: Pirateria için açılan, bütün uygulamalara (Team Scoped) ve Production ortamına açıksa burada da çalışır. `.p8` dosyası yalnızca bir kez indirilebilir.
3. Sunucuda `deploy/.env` içine: `ORDEK_APNS_KEY=` ve `base64 -w0 AuthKey_….p8` çıktısı, `ORDEK_APNS_KEY_ID=` ve anahtarın 10 harflik kimliği. `ORDEK_APPLE_APP_ID` de dolu olmalıdır.

Bildirimler TestFlight ve App Store sürümlerine gider. Xcode'dan doğrudan kurulan sürüm Apple'ın başka bir sunucusunu kullanır, ona gitmez.

## Denemek

İki telefon ve iki hesap gerekir. Birinde arkadaş odası aç, izin ver, ana ekrana dön; öbüründe kodu yaz. Bildirim gelmezse:

- `SELECT player_id, push_platform FROM sessions WHERE push_token IS NOT NULL;` telefonu göstermeli. Göstermiyorsa izin verilmemiştir ya da uygulama anahtarsız çıkarılmıştır.
- `docker compose logs api` içinde `notice not sent` satırı Google'ın ya da Apple'ın cevabını yazar.

## Mağaza formları

Google Play **Data safety** ve App Store **App Privacy** formlarında bildirim adresi "cihaz kimliği" olarak, "uygulama işlevi" amacıyla bildirilir.

## Kod

- `server/internal/push`: gönderim. `server/internal/api/push.go`: metinler ve telefonlar. Ne zaman gideceğine `server/internal/match/room.go` karar verir (`call`).
- `app/push.gd` ve `app/addons/push`: telefon tarafı. Java ve Objective-C++ kodu her dışa aktarmada projeye eklenir.
