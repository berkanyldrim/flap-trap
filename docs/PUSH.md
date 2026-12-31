# Bildirimler

Hangi durumda bildirim gittiği [DESIGN.md](DESIGN.md) içinde, "Bildirimler" başlığındadır. Sunucu Android'e Firebase üzerinden, iPhone'a doğrudan Apple üzerinden gönderir. Anahtarlar yazılana kadar oyun bildirimsiz çalışır.

## Android

1. [Firebase](https://console.firebase.google.com) içinde Flap Trap için bir proje aç (Analytics gerekmez).
2. **Add app → Android**, paket adı `com.berkanyldrim.flaptrap`. İndirilen `google-services.json` dosyası `app/` klasörüne konur ve depoya eklenir; içinde gizli bilgi yoktur.
3. **Project settings → Service accounts → Generate new private key.** Bu dosya **gizlidir**, depoya konmaz. İşleten onu sunucuya kendi bilgisayarından, PowerShell ile koyar:

   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("<dosyanın tam yolu>")) | ssh ubuntu@<sunucu> "sudo bash /opt/noobducky/deploy/push-key.sh fcm"
   ```

   Sunucu yeniden başlar, süren maçlar biter. Anahtar yanlışsa eski ayarlar geri gelir.
4. Yeni APK çıkar. `google-services.json` yoksa dışa aktarma uyarı verir.

## iPhone

1. [Identifiers](https://developer.apple.com/account/resources/identifiers/list) sayfasında `com.berkanyldrim.flaptrap` için **Push Notifications** açılır.
2. [Keys](https://developer.apple.com/account/resources/authkeys/list) sayfasında **Apple Push Notifications service (APNs)** yetkili bir anahtar gerekir. Flap Trap için ayrı bir tane aç, ortamı Production'ı kapsasın. `.p8` dosyası yalnızca bir kez indirilebilir.
3. `.p8` dosyası sunucuya aynı komutla konur; sondaki `fcm` yerine `apns` ve anahtarın 10 harflik kimliği yazılır. Sunucunun `.env` dosyasında `ORDEK_APPLE_APP_ID` de dolu olmalıdır.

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
