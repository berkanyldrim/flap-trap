# Sunucuyu yayına alma

Adres `https://flaptrap.site`: oyunun sunucusu, davet linkleri ve web sayfaları (`/gizlilik`, `/sartlar`, `/hesap-silme`, `/destek`; İngilizceleri `/en` altında) aynı yerdedir. Beko kurulumu 31 Aralık 2026'da onayladı.

Oyun, Oracle makinesinde (Ampere A1, 2 OCPU, 12 GB) Pirateria ve Halı Saha Kralı ile yan yana durur. Kendi klasörü, veritabanı, yedeği ve bellek sınırı vardır. Ortak olan tek şey web kapısıdır: 80 ve 443'ü tek program tutabildiği için HTTPS'i Pirateria'nın Caddy'si verir ve isteği `edge` ağından buraya iletir. Halı Saha Kralı'nın sitesi de böyle çalışır. Beko bunu tünele (Cloudflare Tunnel) tercih etti.

**Ad kuralı:** Compose, her servisin adını girdiği her ağa da yazar. 31 Aralık 2026'da buradaki servisin adı da `api` olduğu için Pirateria'nın istekleri buraya geldi ve Pirateria en çok 40 dakika açılmadı. `edge` ağına giren servis yalnızca bize ait bir ad taşır: `flaptrap-api`.

Kurulum `deploy/` içindedir: `docker-compose.yml` (PostgreSQL, sunucu, günlük yedek), `flaptrap.caddy` (alan adını sunucuya bağlayan Caddy sayfası), `.env.example` (gizli değerlerin boş listesi), `update.sh` (yeni koda geçiş). `docker-compose.local.yml` kendi bilgisayarında denemek içindir, sunucuda kullanılmaz.

## İlk kurulum

1. **Alan adı:** Cloudflare'de sunucunun IPv4 adresini gösteren iki A kaydı: `@` ve `www`. İkisi de **DNS only** (gri bulut) olmalı: turuncu bulutta sunucu herkesi Cloudflare'in adresinden gelmiş görür ve sınırlar yanlış kişiye işler.
2. **Kod:** `git clone https://github.com/berkanyldrim/flap-trap.git /opt/flaptrap`. Depo gizli yapılırsa salt okunur bir deploy key gerekir.
3. **Ayarlar:** `cd /opt/flaptrap/deploy && cp .env.example .env && chmod 600 .env`. En az `POSTGRES_PASSWORD` ve `ORDEK_CONTACT` doldurulur.
4. **Komşular, önce:** aşağıdaki denetim başlatmadan önce bir kez yapılır.
5. **Başlat:** `docker compose up -d --build --wait`. Veritabanı şeması kendiliğinden kurulur.
6. **Caddy:** `flaptrap.caddy` dosyası `/opt/pirateria/deploy/sites/` içine kopyalanır (31 Aralık 2026'dan beri orada). Değişirse önce o klasörde `docker compose exec caddy caddy validate --config /etc/caddy/Caddyfile`, yalnız "Valid configuration" çıkarsa aynı komutun `caddy reload` hali.
7. **Komşular, sonra:** aynı denetim. Biri bile değiştiyse hemen `docker compose stop`.
8. **Denetle:** `https://flaptrap.site/en` sayfasında "Walk, fly, land on your rival" yazmalı (`ORDEK_CONTACT` boşsa sayfa açılmaz).

## Komşuları denetleme

`/healthz` yetmez, her oyunun sunucusu ona `ok` diyebilir. Her adres kendine özgü bir şeyle denenir, dışarıdan ve 20'şer kez:

```sh
dene() { n=0; for i in $(seq 20); do curl -fsSL "$1" | grep -q "$2" && n=$((n+1)); done; echo "$1: $n/20"; }
dene https://pirateria.app/ Pirateria
dene https://api.pirateria.app/admin/ Pirateria
dene https://halisahakrali.site/ "Halı Saha Kralı"
docker inspect -f '{{.Name}} {{range $k,$v := .NetworkSettings.Networks}}{{$k}} {{end}}' $(docker ps -q) | grep edge   # komşuların adları ayrı mı
```

## Günlük işler

| İş | Komut (`/opt/flaptrap/deploy` içinde) |
|---|---|
| Yeni koda geç | `./update.sh` (süren maçlar biter, sakin saatte yap) |
| Durum, kayıtlar | `docker compose ps`, `docker compose logs -f flaptrap-api` |
| Hemen yedek al | `docker compose exec backup pg_dump -Fc -f /backups/elle.dump` |
| Yedeği dene | `docker compose exec postgres createdb -U flaptrap deneme`, sonra `docker compose exec -T postgres pg_restore -U flaptrap -d deneme --no-owner < backups/flaptrap-<gün>.dump` |

Yedekler her gece 03:00'te `deploy/backups/` içine yazılır, ayın her günü için bir dosya kalır. Aynı makinede dururlar; makine giderse yedek de gider. Yayından önce Pirateria'daki `offsite` servisi gibi dışarıya kopyalanmalıdır.

## Yönetim panelini açma

1. Şifreyi işleten kendisi koyar: sunucuda `deploy/admin-password.sh`, ya da kendi bilgisayarından `ssh -t ubuntu@<sunucu> "sudo bash /opt/flaptrap/deploy/admin-password.sh"`. Şifre sorar; boş bırakılırsa uzun bir şifre üretip bir kez gösterir. Sunucu yeniden başlar, süren maçlar biter.
2. `https://flaptrap.site/admin/` adresinde kullanıcı adı `admin` ve bu şifreyle girilir, kod boş bırakılır. Panel anahtarı gösterir; doğrulama uygulamasına (Google Authenticator gibi) eklenip kodu yazılınca 2FA kurulmuş olur. Bunu şifreyi koyar koymaz yap: o ana kadar yalnız şifre korur.

Şifre değişince (aynı komut) bütün girişler kapanır, 2FA kalır. Telefon kaybolursa 2FA şununla silinir ve ilk girişte yeniden kurulur: `docker compose exec postgres psql -U flaptrap -c 'DELETE FROM admin_key'`. Panel açılmıyorsa `docker compose logs flaptrap-api | grep admin` nedenini söyler.

## Bilinmesi gerekenler

- Maçlar bellektedir. Sunucu yeniden başlarsa süren maçlar silinir, hesaplar ve cüzdanlar kalır.
- Makine ortaktır: makine kapanırsa üç oyun da kapanır.
- Pirateria'nın Caddy'si durursa flaptrap.site ve online maçlar da açılmaz. Botla oyun etkilenmez.
