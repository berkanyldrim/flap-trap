# Sunucuyu yayına alma

Adres `https://flaptrap.site`: oyunun sunucusu, davet linkleri ve web sayfaları (`/en`, `/gizlilik`, `/sartlar`, `/hesap-silme`, `/destek`) aynı yerdedir. Beko kurulumu 31 Aralık 2026'da onayladı.

Oyun, Pirateria'nın çalıştığı ücretsiz Oracle makinesine (Ampere A1, 2 OCPU, 12 GB) yanına kurulur. HTTPS'i Pirateria'nın Caddy'si sağlar. Kendi veritabanı, kendi yedeği ve bellek sınırı vardır; iki oyun birbirinin verisine dokunmaz. Kurulum `deploy/` içindedir:

| Dosya | İş |
|---|---|
| `docker-compose.yml` | PostgreSQL, sunucu, günlük yedek |
| `noobducky.caddy` | alan adını sunucuya bağlayan Caddy sayfası |
| `.env.example` | gizli değerlerin boş listesi |
| `update.sh` | yeni koda geçiş |

## İlk kurulum

1. **Alan adı:** Cloudflare'de sunucunun IPv4 adresini gösteren iki A kaydı: `@` ve `www`. İkisi de **DNS only** (gri bulut) olmalı: turuncu bulutta sunucu herkesi Cloudflare'in adresinden gelmiş görür ve sınırlar yanlış kişiye işler.
2. **Depo:** sunucuda özel depo için salt okunur bir *deploy key* gerekir (Pirateria'nın `docs/DEPLOY.md` dosyası, 2. bölüm). Bir anahtar tek depoya eklenebilir, bu yüzden Flap Trap için ikinci bir anahtar üretilir.

   ```sh
   ssh-keygen -t ed25519 -N '' -f ~/.ssh/noobducky && cat ~/.ssh/noobducky.pub
   GIT_SSH_COMMAND='ssh -i ~/.ssh/noobducky' git clone git@github.com:berkanyldrim/noobducky.git /opt/noobducky
   git -C /opt/noobducky config core.sshCommand 'ssh -i ~/.ssh/noobducky'
   ```

3. **Ayarlar:** en az `POSTGRES_PASSWORD` ve `ORDEK_SMTP_*` doldurulur.

   ```sh
   cd /opt/noobducky/deploy
   cp .env.example .env && chmod 600 .env && nano .env
   ```

4. **Başlat:** veritabanı şeması kendiliğinden kurulur.

   ```sh
   docker compose up -d --build --wait
   ```

5. **Caddy:** `noobducky.caddy` dosyasını kopyala, önce denetle, sonra yükle. Denetleme hata verirse yükleme; Pirateria eski ayarla çalışmayı sürdürür.

   ```sh
   mkdir -p /opt/pirateria/deploy/sites
   cp noobducky.caddy /opt/pirateria/deploy/sites/
   cd /opt/pirateria/deploy
   docker compose exec caddy caddy validate --config /etc/caddy/Caddyfile
   docker compose exec caddy caddy reload --config /etc/caddy/Caddyfile
   ```

6. **Denetle:** `https://flaptrap.site/healthz` `ok` demeli.
7. **Uygulama:** adres `app/project.godot` içinde `noobducky/server_url` ayarındadır; değişirse yeni sürüm çıkarılır.

## Günlük işler

| İş | Komut (`/opt/noobducky/deploy` içinde) |
|---|---|
| Yeni koda geç | `./update.sh` (süren maçlar biter, sakin saatte yap) |
| Durum, kayıtlar | `docker compose ps`, `docker compose logs -f api` |
| Hemen yedek al | `docker compose exec backup pg_dump -Fc -f /backups/elle.dump` |
| Yedeği dene | `docker compose exec postgres createdb -U noobducky deneme`, sonra `docker compose exec -T postgres pg_restore -U noobducky -d deneme --no-owner < backups/noobducky-<gün>.dump` |

Yedekler her gece 03:00'te `deploy/backups/` içine yazılır, ayın her günü için bir dosya kalır. Aynı makinede dururlar; makine giderse yedek de gider. Yayından önce Pirateria'daki `offsite` servisi gibi dışarıya kopyalanmalıdır.

## Bilinmesi gerekenler

- Maçlar bellektedir. Sunucu yeniden başlarsa süren maçlar silinir, hesaplar ve cüzdanlar kalır.
- Sunucunun `edge` ağındaki adresi sabittir (172.30.0.20). Boş bırakılırsa Caddy'nin adresini (172.30.0.2) kapabilir ve Pirateria'nın Caddy'si açılamaz.
- Compose dosyası `edge` ağını oluşturmaz, Pirateria'nınkini kullanır.
