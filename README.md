# Flap Trap

1'e 1, sıra tabanlı 3D tavuk oyunu. Tasarım ve kararlar: [docs/DESIGN.md](docs/DESIGN.md)

## Sunucuyu çalıştırma

```sh
docker compose -f deploy/docker-compose.local.yml up -d --build --wait   # sunucu http://localhost:8080
docker compose -f deploy/docker-compose.local.yml down                   # kapatır, veriler kalır (-v ile silinir)
```

Windows'ta PowerShell kullan. Derleme `failed to execute bake` derse terminal klasöre küçük harfli `c:` ile girmiştir: `cd C:\...` ile yeniden gir.

Kayıt kodları gerçek adrese gitmez, http://localhost:8028 adresindeki posta kutusuna düşer. Veritabanı 5433 kapısındadır, testler de onu kullanır:

```sh
cd server
export ORDEK_TEST_DATABASE_URL=postgres://postgres:ordek@localhost:5433/postgres
go test -race ./...   # adres verilmezse veritabanı testleri atlanır
```

Canlıda maille kayıt ve şifre yenileme için bir posta sunucusu gerekir (`ORDEK_SMTP_ADDR`, `ORDEK_SMTP_FROM`, `ORDEK_SMTP_USER`, `ORDEK_SMTP_PASSWORD`). Google ve Apple girişi ile davet linklerinin ayarları `server/cmd/api/main.go` dosyasının başında yazar. Sunucu canlıda HTTPS sağlayan bir vekil sunucunun (Caddy gibi) arkasında çalışmalıdır; hazır kurulum: [docs/DEPLOY.md](docs/DEPLOY.md).

## Uygulamayı çalıştırma

Godot 4.8 ile `app/project.godot` dosyasını aç ve F5'e bas. Komut satırından:

```sh
godot --headless --path app --import              # ilk açılışta bir kez
godot --path app
ORDEK_SERVER=http://localhost:8080 godot --path app   # kendi sunucunla
godot --headless --path app -s tests/check.gd     # kurallar, botlar, kozmetik şartları
godot --headless --path app -s tests/ads.gd       # reklamların zamanı ve ödülü
godot --headless --path app -s tests/till.gd      # İnci satın alma
godot --headless --path app -s tests/tap.gd       # tahtaya dokunma
godot --headless --path app -s tests/lesson.gd    # öğretici baştan sona
godot --path app -s tools/bake.gd                 # modelleri yeniden üretir
godot --headless --path app --install-android-build-template --export-release Android build/flap-trap.apk
```

Editörde F5 ile kendi sunucuna bağlanmak için editörü bu adresle aç (PowerShell, depo klasöründe):

```powershell
$env:ORDEK_SERVER = "http://localhost:8080"
& "$HOME\Desktop\Godot_v4.8-stable_win64.exe" --path app -e
```

Telefonda denenecek APK da `--export-release` ile çıkar: `--export-debug` oyunu yavaşlatır. Anahtar `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` ve `_PASSWORD` ile verilir.

Uygulamanın bağlandığı adres `app/project.godot` içindeki `flaptrap/server_url` ayarıdır. Boşken yalnızca bota karşı oynanır. Davet linklerinin adresi de budur; değişince Android sürümü yeniden çıkarılmalıdır. Google girişi için `flaptrap/google_client_id` ayarına Google'ın web kimliği yazılır (bkz. `docs/DESIGN.md`). Reklamlar: [docs/ADS.md](docs/ADS.md), İnci satışı: [docs/STORE.md](docs/STORE.md), bildirimler: [docs/PUSH.md](docs/PUSH.md), iPhone sürümü: [docs/IOS.md](docs/IOS.md).
