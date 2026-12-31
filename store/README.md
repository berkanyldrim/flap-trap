# Mağaza görselleri

`node store/build.js <çıktı klasörü> [hedef]` bütün görselleri oyunun kendisinden yeniden üretir. Hedef olarak klasör adının bir parçası yazılabilir: `iphone`, `ipad`, `header`, `telefon`, `tablet`. Godot 4.7, xvfb-run, ImageMagick ve Playwright gerekir; önce `godot --headless --path app --import`. `SHOTS=<klasör>` verilirse oyundan alınan resimler saklanır, yerleşimi ayarlarken sonraki çalıştırmalar kısa sürer.

- `shots.gd`: gerçek oyun ekranları. **Oyun yalnızca Türkçedir:** İngilizce ekranlarda yazılar yalnızca resim için `EN` listesinden değiştirilir. Çevirisi olmayan bir yazı görünürse çalışma hata verir. Oyuna İngilizce gelince liste oradan alınmalıdır.
- `props.gd`: tavuklar, boss'lar ve eşyalar, arka plansız.
- `build.js`: sekiz kare tek uzun resim olarak kurulur (`wall`), eşyalar bu yüzden yan kareye taşabilir. Başlıklar `HEADS`, renkler `PAPER`, geniş görseller `poster` içinde.
- `art`: boş telefon ve tablet, ekranın köşeleri yanındaki json dosyasında. hali-saha-krali deposundaki `store/art/models.py` ile çizildi.
- `pearls.py`: İnci paketlerinin App Store Connect'teki **Image** alanı için 1024 × 1024 görselleri: `python3 store/pearls.py <çıktı klasörü> [100|250|550|1200]` (`pip install bpy`, `DRAFT=1` hızlı taslak). Apple üstünde [yazı istemiyor ve sol alt köşeye uygulama ikonunu koyuyor](https://developer.apple.com/app-store/promoting-in-app-purchases/).

| Klasör | Ölçü | Nereye |
|---|---|---|
| app-store/header | 3840 × 1646 | App Store Connect, Header |
| app-store/search-results | 3840 × 2560 | App Store Connect, Search Results |
| app-store/header-ve-search-ortak | 5244 × 2950 | İkisine birden uyan tek görsel (Universal) |
| app-store/iphone-6.3 | 1206 × 2622 | iPhone ekran görüntüleri, zorunlu ölçü |
| app-store/iphone-6.9 | 1320 × 2868 | Büyük iPhone, isteğe bağlı |
| app-store/ipad-13 | 2064 × 2752 | iPad, uygulama iPad'de de açıldığı için zorunlu |
| google-play/one-cikan-gorsel | 1024 × 500 | Feature graphic |
| google-play/telefon | 1080 × 1920 | Phone screenshots |
| google-play/tablet | 1440 × 2560 | 7 ve 10 inç tablet, yalnızca oyun ekranı |

Ölçüler ve güvenli alanlar 31 Aralık 2026'da Apple'ın [görsel](https://developer.apple.com/help/app-store-connect/reference/app-information/creative-assets-specifications) ve [ekran görüntüsü](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications) sayfalarından okundu. Header ve Search Results görsellerinde fiyat, ödül iddiası ve başka mağaza adı [istenmiyor](https://developer.apple.com/app-store/asset-best-practices/).

## Web sitesi

`bash store/web.sh` sitenin görsellerini `server/internal/api/site` içine yeniden çizer (`web.gd` sahneleri kurar). Oyun bir mağazada yayına girince `server/internal/api/pages.go` içindeki `stores` listesinde o mağazanın `Live` değeri `true` yapılır; "Yakında" yazan kutu bağlantıya döner. Her sayfanın Türkçesi ve İngilizcesi `server/internal/api/pages` içindedir; birini değiştirirsen ötekini de değiştir. `site.css` değişince `layout.html` içinde adının sonundaki sayıyı artır, yoksa tarayıcı bir saat eskisini kullanır.
