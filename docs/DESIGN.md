# Flap Trap: tasarım

Sıra tabanlı, 1'e 1, 3D tavuk düellosu. Hedef: Android ve iOS.
Oynanabilir web denemesi: `prototype/index.html` (görünüm ve his için referans).

## Oyun kuralı: "Yürü ya da Uç"

- 6x6 tahta. Dört karede **saman balyası** durur, oraya basılamaz (32 kare kalır). Balyalar her maçta başka yere konur ve maç boyunca yerinde kalır; sunucu seçer, iki oyuncu aynı tahtayı görür. İkisi rastgele, diğer ikisi merkeze göre karşılarındadır, böylece tahta iki tarafa da eşittir ve hiçbir kare sıkışıp kalmaz (`Bales`). 25 Aralık 2026'da göletin yerine tahta, ördeğin yerine tavuk geldi; kural aynı kaldı.
- Sırası gelen tavuk ya **yürür** (8 yönde 1 kare) ya da **uçar** (düz çizgide tam 3 kare, aradakilerin üstünden geçer).
- Kalktığı kareye yumurta bırakır, oraya bir daha basılamaz.
- Rakibin üstüne konan raundu kazanır: **GÜM!** Hamlesi kalmayan kaybeder.
- 2 raunt alan maçı kazanır. İlk başlayan rastgele seçilir, sonra her rauntta değişir.
- Tavuklar merkeze göre simetrik başlar ve ilk hamlede birbirine ulaşamaz.
- Hamle süresi 10 saniye. Süre dolarsa sunucu oynar; üst üste 3. kez dolarsa maç hükmen kaybedilir. Bağlantısı kopan oyuncu için de aynı kural geçerli.

Neden bu kural: botların 3.000 maçında ilk başlayan %54 kazandı, rauntlar ortalama 25 hamle sürdü, üçte biri çarpmayla bitti. Satrançtaki L hamlesinde ise çarpma hakkı hep tek oyuncuda kalıyordu.

### Boss'lar

İki oyuncu oynarken tahtada bir de boss vardır ve ikisinin de işini zorlaştırır. Bot, arkadaş ve online maçlarda çıkar; **dereceli maçta yoktur**. Bir maçın rauntlarında sırayla başka bir boss gelir.

| Boss | Görünüşü | Ne yapar | Tahtaya etkisi |
|---|---|---|---|
| Kurbağa Kral (`frog`) | Mor, taçlı, asık suratlı kurbağa | Tavuk gibi 1 kare yürür ya da düz 3 kare uçar, bir kareye atlar; uçarken üstünden geçtiği iki kare de tehlikelidir | Kalktığı kare kırılır |
| Kızgın Boğa (`bull`) | Kızıl kahve, beyaz boynuzlu, altın burun halkalı | Sekiz yönden birine, çaprazlar dahil, sonuna kadar koşar, saman balyası onu durdurur; o çizgideki her kare tehlikelidir. Başka yolu varken geldiği yere geri koşmaz | Hiçbir şey kırmaz |
| Köstebek (`mole`) | Sarı baretli, pembe pençeli, toprak yığınında | Toprağa girer, boş bir kareden çıkar; o kare ve dört yanı tehlikelidir | Girdiği yer çukur olur |
| Kara Karga (`crow`) | Lacivert, kırmızı atkılı, tahtanın arka kenarında durur | Tahtada yer tutmaz, iki kareye taş düşürür | Taş düşen iki kare kırılır |

- Hepsi vuracağı kareleri önceden **mor karelerle** gösterir, üstlerinde kalan hamle sayısı yazar. İki tavuk da birer hamle yapınca vurur ve yeni hedefini seçer; seçebiliyorsa bir tavuğun gidebileceği yeri seçer.
- Mor karede duran, yani boss'un geçtiği yolda kalan raundu kaybeder; yalnızca kalkan kurtarır. İkisi birden yakalanırsa son oynayan kaybeder, çünkü tehlikeyi en son o gördü. Boss'un üstüne konulamaz.
- Rakibin üstüne konmak boss'tan önce sayılır: hamle raundu bitirirse boss vurmaz.
- Orta botların boss başına 600 rauntunda (`TestBossesAreFair`; ilk başlayanın payı %40 ile %60 arasında kalmak zorundadır):

| Boss | İlk başlayan kazandı | Ortalama hamle | Boss'un bitirdiği raunt |
|---|---|---|---|
| Kurbağa Kral | %53 | 14 | %8 |
| Kızgın Boğa | %58 | 16 | %18 |
| Köstebek | %53 | 13 | %27 |
| Kara Karga | %54 | 11 | %41 |

Bu sayılar tahtada güçler varken ölçüldü. Boğa önceden yalnızca satır ve sütun boyunca, hep sonuna kadar koştuğu için tahtanın kenarında kalıyor, koşularının %39'unda geldiği yere dönüyordu. Şimdi koşularının %40'ı çapraz (`TestBullGoesEverywhere`).

Karga üç taş atınca ilk başlayan %61 kazanıyordu, bu yüzden iki taş atar.

### Güçler

Tahtada güçler belirir (`Drop`), üstüne konan alır. Dereceli maçta boss gibi bunlar da **yoktur**: lig puanı şansa bağlı olmasın.

| Güç | Görünüşü | Ne yapar |
|---|---|---|
| Altın kanat (`wings`) | Altın tüylü bir çift kanat, alanın sırtına takılır | Bir kez her yöne, çapraz dahil, 1 ile 3 kare arası uçar. Normal bir hamle onu harcamaz |
| Kalkan (`shield`) | Mavi beyaz şövalye kalkanı; alan yanında taşır, açılınca çevresinde enerji kubbesi olur | Tavukta bekler, ilk tehlikede kendiliğinden açılır: rakip üstüne konabilecekken ya da boss vururken. Açılınca tavuğun bir sonraki hamlesine kadar, yani **bir el**, ne rakip ne boss zarar verebilir; sonra biter. Boss vurursa altındaki kare sağlam kalır, boss geri seker |
| Mısır (`corn`) | Yapraklı koçan | Hemen bir hamle daha yapar. Boss bu hamleyi saymaz, çünkü rakip daha cevap vermedi |

- Raunt bir güçle başlar, her 4 hamlede bir yenisi gelir, tahtada en çok 2 tane durur. Olabiliyorsa iki tavuğun da hemen ulaşamayacağı bir kareye konur.
- Boss güç duran bir karede durmaz; karganın taşı düştüğü karedeki gücü yok eder.
- Hareket kuralı değişmedi: kanat, tek hamlelik bir istisnadır.

### Karelerdeki işaretler

Yuvarlak halka yoktur, ışık karenin kendisine oturur (`app/mark.gd`, `app/shaders/mark.gdshader`):

| İşaret | Görünüşü |
|---|---|
| Yürü | Dolu camgöbeği kare, köşe çizgileri, gidilecek yöne bakan tavuk ayak izi |
| Uç | Altın sarısı kare, köşe çizgileri, kanat |
| GÜM! | Kırmızı, köşelerinden sarı kıvılcım çıkan, hızlı atan kare; rakibin başının üstünde kırmızı rozet |
| Boss yolu | Çapraz çizgili mor kare, açık renk kapalı çerçeve; oklar boğanın koştuğu, kurbağanın uçtuğu yöne ya da köstebeğin çıktığı yerden dışarı akar |
| Boss'un ineceği yer | Çapraz çizgili mor kare, içe kapanan kareler. Vuruştan önceki son hamlede boss'un bütün kareleri kırmızı yanıp söner |

Tehlikeli kareye gidilebiliyorsa hamle işareti küçülür, mor çerçeve çevresinde görünür kalır. Konunca karelerin kenarları dışa doğru parlayıp söner.

### Ses

`app/sound.gd` çalar, dosyaları `python3 app/tools/sounds.py` üretir. Hayvan, kanat, vuruş ve taş sesleri bigsoundbank.com'daki CC0 kayıtlardan kesilir (liste `app/sounds/LICENSE.txt`); kalanı kodla üretilen hışırtıdır. Müzik, ezgi, çan ve düğme sesi yoktur (Beko, 2026-12-25 ve 26): yalnızca hayvanların ve eşyaların çıkardığı sesler duyulur. Ses menüdeki **Ayarlar**'dan ya da maçtaki hoparlör düğmesinden kapatılır; seçim telefonda saklanır.

### Kazanma sahnesi

Maç bitince tahta kapanır, kutlama alanı açılır: kazanan yüksek kürsüde, üstünde taç, arkasında ışık ve konfeti; kaybeden alçak kürsüdedir (`app/stage.gd`). Telefon az hareket istiyorsa konfeti yağmaz.

Kaybeden tavuğun kafasına bir yumurta düşer ve kırılır; şapkası varsa önce o uçar (`Chicken.egg`, `models/splat.scn`). Son raunt dışında hamlesi kalmadığı için kaybeden tavuğun başına da tahtada aynı şey gelir.

## Değişebilen tavuk ve kozmetikler

Kural: **kozmetik yalnızca görünüştür**, oyunu etkilemez.

Tavuk tek parça model değildir, yuvalardan oluşur:

| Yuva | Ne değişir |
|---|---|
| `chicken` | Tavuğun kendisi (başka bir tavuk modeli) |
| `color` | Gövde ve kanat rengi |
| `face` | Yüz: tavuğu başka birine çevirir (ten, saç, bıyık, gözlük, kaş, göz kapağı) |
| `hat` | Şapka |
| `neck` | Boyun aksesuarı |
| `splash` | GÜM! efekti |
| `theme` | Oyunun teması: ekranlar, yazı tipi, tahta ve bahçe renkleri. Yalnızca seçen görür |
| `versus` | VS ekranındaki arka plan. Herkes kendi yarısını seçer, rakip de görür |

- Liste `config/cosmetics.json` içindedir. Yeni eşya veya yeni yuva (örneğin uçuş izi) oraya eklenir, sunucu kodu değişmez.
- Sunucu seçimi listeden doğrular ve iki oyuncunun görünümünü maç bilgisiyle gönderir.
- **Her tavuk modelinin uyması gereken şartlar:**
  - Bağlantı noktaları: `socket_hat`, `socket_neck`. İbik `comb` adlı parçadır, şapka takılınca gizlenir. Şapkanın kökünde `comb` işareti (meta) varsa ibik önünde görünür: pervaneli şapka, çiçek tacı. `comb` parçasında `soft` işareti varsa (İpek Tavuk'un ponponu, Civciv'in perçemi) her şapka onu gizler.
  - Malzeme adları: `body`, `wing` (renk bunlara uygulanır) ve `flight` (uzun kanat tüyleri, altın kanat gücünde altın olur). Üçü de `shaders/plumage.gdshader` kullanır.
  - Yüz: `head` altında `jaw`, `brow_l`, `brow_r`, `eye_l/flat/lid`, `eye_r/flat/lid`. Yüzler bunları oynatır.
  - Animasyon adları: `idle`, `walk` (1 kare yürüme), `hop` (yandaki rakibin üstüne atlama), `fly`, `land`, `fall`, `wet`, `win`, `sad`. `wet` tahtadan düştükten sonraki halidir: tavuk baş aşağı, ayakları yukarıda; `fall` bu duruşta biter.
  - Bu şartları `app/tests/check.gd` denetler.
- Uygulamada her eşya bir sahnedir: `app/cosmetics/<yuva>/<id>.scn`. Renk listedeki iki değerdir: `body` ve `wing`. Üçüncü değer `spot` varsa gövdede o renkte benekler çıkar (Benekli, Çilek, Leopar); benekleri `plumage.gdshader` çizer.
- **VS arka planı** bir gölgelendiricidir: `app/cosmetics/versus/<id>.gdshader`. İsimler koyu bir şeridin üstünde yazar, her arka planda okunur. 2'si herkesindir (Güneş Işınları, Su Halkaları), 16'sı satılıktır. Ülke ve şehir ekranları (İstanbul, Kapadokya, Bakü, Paris, Londra, Fuji Dağı, Mısır, Rio) ortak çizimlerini `places.gdshaderinc` içinden alır; ortayı oyuncunun resmi kapattığı için simge yapılar kenarlarda durur. Bota karşı maçtan önce de 3 saniye görünür; mağazada ve **Tavuğum**'da dokununca tam ekran açılır.
- **Tavuk türleri:** Klasik herkesindir; Civciv, İpek Tavuk, Horoz, Hindi ve Punk Tavuk satılıktır. Hepsi `bake_chicken(tür)` ile yapılır: gövde, hareketler ve bağlantı noktaları ortaktır, tüy, ibik, kuyruk ve boy değişir. Renkler hepsine uygulanır.
- **Yüzler** `bake_faces` içindedir. Emoji gibi ifadeler değil, farklı insanlardır (Berkan, 2 Ocak 2027): Dede, Pala Usta, Nine, Profesör, Çilli Kız, Korsan, Diva ve Rock Yıldızı satılıktır, "Kendi Yüzü" herkesindir. Gaga burun olarak kalır. Kimlikleri eski ifadelerinkidir (`happy`, `angry`…), böylece alınmış olanlar geçerli kalır. Sahnenin kökündeki işaretler (`open`, `mood`, `lift`, `jaw`, `lid`) göz kapağını, kaşı, gagayı ve göz kapağının rengini söyler; `jaw`, `brow_l`, `brow_r` ve `comb` adlı çocuklar başın aynı adlı parçasıyla oynar (ibiğe bağlı saç şapkanın altında gizlenir); `chicken.gd` bunları animasyonun üstüne koyar, göz kırpma sürer. Korkunca, kazanınca ve kaybedince tavuk o anın yüzünü gösterir.
- **Desenli fularlar** `bake_cloths` içindeki kumaşlardan yapılır (`models/cloth_*.res`). Yeni desen orada bir satırdır. Ülke bayrakları `flag` içindedir: Türkiye, Azerbaycan, Almanya, Fransa, İtalya, İspanya, Birleşik Krallık, Brezilya, Arjantin, Japonya, ABD, Kanada, Hollanda, Belçika, İsviçre, İsveç, Fas, Pakistan. Gökkuşağı renkli eşya yapılmaz (Berkan, 29 Aralık 2026).
- Mağazada ve **Tavuğum**'da küçük resim eşyanın yuvasına göre çekilir (`Face.aim`): tavuk boydan, yüz, şapka ve fular yakından. Mağaza her seferinde tek bir türü çizer, çünkü her resim için bir tavuk hazırlanır.
- Şapkalar bir kez yapılır, bu şartlara uyan her tavuğa takılır. Büyük kafalı bir tavuk için ölçek, bağlantı noktasında ayarlanır.

## Temalar

Üç tema herkesindir, oyuncu **Tavuğum**'dan değiştirir: **Güneşli Bahçe**, **Fener Gecesi**, **Nilüfer Bahçesi**. Tavuklar temayla değişmez.

- Düğmelerin yeri, boyu ve yazı tipi her temada aynıdır, yalnızca renkler değişir. Renkler `app/look.gd` içindedir, ekranlar renk yazmaz.
- Bir temanın bütün renkleri tamam mı ve yazıları okunuyor mu, `app/tests/check.gd` denetler.
- Tema renkleri tek seferde değişir (`Look.paint`): her değişiklik ayrı bildirilirse bütün ekranlar yeniden çizilir ve telefon donar.
- Fener Gecesi'nin fenerleri ışık kaynağı değildir, yalnızca parlak görünür. Ek ışıklar telefona pahalıdır.

### Arayüz

Görünüm oyuncak bloklarına benzer: kalın çerçeve, altta dudak, üstte parıltı; basınca düğme aşağı iner (`app/toy.gd`). Başlık ve düğmeler Baloo 2, metinler Nunito ile yazılır. Gemini'nin 28 Aralık 2026'daki analizinden bize uyanlar alındı.

- **Düğmeler:** dolu ana renk o ekrandaki asıl iştir ve ekranda tektir; açık renk ikinci iştir (`Second`); gri kullanılamaz; kırmızı geri alınamaz (`Danger`).
- **Ana menü:** maç türü sekmeleri ve tek bir OYNA. Hesabı olmayanda Bot seçili gelir, böylece hemen oynanır. Tavuğa dokununca sevinir, parmakla döner.
- **Alt çubuk:** Mağaza, Tavuğum, Ana menü, Sıralama, Ayarlar.
- **Tavuk ve çiftlik** yalnızca ana menüde, Tavuğum'da ve maçta çizilir (Berkan, 2 Ocak 2027): en ağır iş odur. Öteki ekranların hepsi kendi başına sayfadır: kendi başlığı ve düz zemini vardır, arkasında hiçbir şey çizilmez ve kımıldamaz (`show_world`), bir şey değişmedikçe sayfa da yeniden çizilmez.
- **Maç geçmişi** (Ayarlar): son 50 maç. Bota karşı oynananlar telefonda (`Online.history`), ötekiler sunucuda durur.
- **Maç:** üstte raunt ve boss, altında iki oyuncu: kazanılan rauntlar yumurtayla, kalan hamle ayak iziyle. Süre sırası gelenin resminin çevresinde azalır, son 3 saniyede kızarır. Kural şeridi ilk 3 maçta ya da **?** ile görünür. Online maçtan çıkarken sorulur.
- Oyunda ekrandaki ad **Flap Trap**'tir. Android'de de iPhone'da da kimliği `com.berkanyldrim.flaptrap`'tir. Mağazada yayımlandıktan sonra değiştirilemez.

### Öğretici

Oyunu ilk kez açan oyuncu menüden önce öğreticiyi görür (Berkan, 30 Aralık 2026). Her adımda küçük bir tahta ve yapılacak tek iş vardır: yürü, uç, rakibin üstüne kon, hamlesiz bırak, boss'tan kaç, güç al. Adımlar gerçek kuralla oynanır, yalnızca o adımın hamleleri açıktır, kaybedilemez.

- Adımlar ve metinler `app/lesson.gd` içinde bir listedir; `main.gd` oynatır (`teach`, `learned`). Denemesi `app/tests/lesson.gd`.
- **Geç** ile atlanır, **Ayarlar > Nasıl oynanır?** ile yeniden açılır. Sonu kolay bota karşı ilk maça götürür.
- Daha önce maç yapmış oyuncuya ve davet linkiyle gelene kendiliğinden açılmaz. Bittiği ya da geçildiği telefonda saklanır (`taught`); yarıda kapanırsa bir daha açılır.
- Maç sayılmaz: reklam sayacına ve kural şeridinin 3 maçına girmez.

### Görüntü

Uygulama Compatibility (OpenGL) ile çizer. [Godot'nun listesine](https://github.com/godotengine/godot-docs/blob/4.8/tutorials/rendering/renderers.rst) göre hacimsel sis ve ekran yansıması burada yoktur; ışık geçirgenliğinin yalnızca sade bir hali vardır. Karşılıkları:

| Başlık | Nasıl yapıldı |
|---|---|
| Texture | Ahşap, boyalı tahta, çatı, çim, ağaç kabuğu ve saman gerçek yüzey fotoğraflarından gelir (`app/textures`); taş ve tüy `app/tools/bake.gd` içinde üretilir |
| Shadow | Tek güneş gölgesi; çalı, ot ve tüylerin dibi köşe renkleriyle, eşyaların altındaki çim `ground.res` ile koyulaşır |
| Normal map | Bütün bu yüzeyler |
| Subsurface scattering | Yerine `backlight` ve kenar ışığı: yaprak, tüy, kumaş |
| Planar reflection, water caustics | Su kalkınca ikisi de kaldırıldı |
| Tavuğun ışığı | Fizik yerine seçilmiş renkler (`shaders/plumage.gdshader`), aşağıda |
| Volumetric fog | Yerine saydam ışık huzmeleri (`shafts.gdshader`) ve uzaklık sisi |
| Emissive bloom | `Environment` parlaması; 1'den parlak renkler parlar: kurbağanın atlayış yolu, fenerler |

120 karenin ortalaması art arda iki kez saniyede 55 karenin altında kalırsa `main.gd` parlama ve huzmeleri kapatır; 40'ın altında kalırsa çözünürlüğü de azaltır. Bulduğu seviyeyi bir hafta hatırlar, böylece yavaş bir telefon her açılışta yeniden takılmaz.

**Eski telefonlar için** (28-29 Aralık 2026):

- `bake.gd` her modeli kaydederken `lighten` ile hafifletir: aynı malzemeli hareketsiz parçalar birleşir ve her ağın daha az üçgenli halleri eklenir. Godot, fark 2 pikselin altındaysa sadesini çizer (`mesh_lod/lod_change/threshold_pixels`).
- Ot, çiçek, çalı ve ağaçlar çimin 7 birimlik parçalarına bölünür (`patches`); ekranın dışındaki parça çizilmez.
- VS ekranı açıkken arkasındaki dünya çizilmez. iPhone'da o oturumun ilk maçı bunun dışındadır: maça özgü türler orada hazırlanır (`arm`, `Paints.LATE`), çünkü iPhone'un OpenGL'i hazırlananı saklamıyor görünüyor ve her açılış ilk açılış gibi sürüyor (telefonda ölçülmedi).
- **Açılış** (Galaxy A07'de ilk açılışta 30, ilk maçta 25-30 saniye donma görüldü, 29 Aralık 2026): telefon her malzeme türünün gölgelendiricisini ilk gördüğünde derler ve bu sırada durur. Bu yüzden oyun `boot.tscn` ile açılır: çiftliğin resmi (`icons/boot.png`, `tools/cover.gd`) ve bir çubuk görünürken bütün türler tek tek hazırlanır (`main.gd` içinde `prepare`), "oyna"ya veya hamleye iş kalmaz. Telefon sonucu saklar; uzun bekleme yalnızca kurulumdan ve güncellemeden sonradır. Telefonun ve Godot'nun açılış ekranı da aynı resimdir, böylece renk değişmez.
- 3D her şey `paints.gd` içindeki 16 malzeme türünden birini kullanır (`Paints.KINDS`). Yeni bir özellik karışımı yeni bir tür demektir ve eski telefonda saniyeler sürer; `bake.gd` malzemeleri türlerine uydurur, `tests/check.gd` yabancı tür bulursa hata verir.
- Küçük parçalar (`SPECK`) ve çerçevenin içindeki tahtalar gölge düşürmez, dönmemiş dokulu parçalar da birleşir: maçta çizim sayısı yaklaşık beşte bir azaldı.
- Her telefon kendi hızına göre ayarlanır (`keep_up`, `ease_off`; sınırlar `LIMITS`): 55 karenin altında parlama ve ışık huzmeleri kapanır; 40'ın altında çözünürlük iki adımda %64'e iner; hâlâ 30'un altındaysa gölgeler bir sonraki açılışta kalkar. Sonuç saklanır, haftada bir bir adım geri denenir.
- 100 Hz ve üstü ekranda oyun ekran hızının yarısında çalışır (120 yerine 60): güçlü telefon boşuna ısınmasın.
- Sonraki açılışlarda telefon hazır olduğundan türler ikişer, dörder, sekizer geçilir (`Paints.pace`).
- Yuvarlak tavuk resimleri kare başına bir tane çizilir, sonra saklanır (`Face._drawn`): aynı resim ikinci kez çizilmez.

**Tavuklar uygulama ikonundaki tavuğa benzer** (Beko, 28 Aralık 2026). Stüdyoların boyalı görünüm için kullandığı yöntemlerden telefona uyanlar:

| Yöntem | Örnek | Bizde |
|---|---|---|
| Işığı renk geçişiyle boyamak (half-Lambert, ramp) | [Team Fortress 2](https://www.cs.princeton.edu/courses/archive/fall07/cos597B/papers/mitchell-team-fortress.pdf), [VALORANT](https://www.riotgames.com/en/news/valorant-shaders-and-gameplay-clarity) | Sıcak gölge, yumuşak geçiş, üstten kenar ışığı. Renkler temadan gelir (`plumage`) |
| Gölgeyi modele pişirmek | [80.lv, mobil oyunlar](https://80.lv/articles/001agt-004adk-modeling-texturing-tips-for-mobile-games) | Köşelerin karanlığı ve alttaki sıcak ton köşe renklerinde (`shade`) |
| Fırça izi, az ve büyük ayrıntı | Team Fortress 2 | `strokes`, `marks`, `lock`, `feather` dokuları kodla boyanır |
| Kenarı tutamlarla bozmak, ışığını gövdeden almak | [Airborn](https://80.lv/articles/airborn-creating-characters-for-a-stylized-3d-animation) | Yanakta, sırtta ve bacakta sivri tüy tutamları |
| Ayrıntıyı yüze ayırmak | [Overwatch](https://80.lv/articles/overwatch-technical-overview) | Göz tek gölgelendiricidir (`eye.gdshader`); göz kapağı, kaş ve dilli gaga her harekette ruh halini gösterir (`brow`) |
| Koyu dış çizgi | İkonun kendisi | `outline.gdshader`: siyah değil, parçanın kendi renginin koyusu |

Bir tavuk (şapka ve fularla, çizgisi dahil) yaklaşık 42 bin üçgendir; yeni parça eklerken bunu aşma.

**Hazır malzemeler** kalkan dışında [Poly Haven](https://polyhaven.com/license)'dan gelir ve CC0'dır: ticari kullanım serbesttir, isim yazmak gerekmez. Listesi `app/textures/LICENSE.txt` içindedir; `app/tools/assets.py` indirir ve telefona göre küçültür. Fıçı, kova, sepet, sandık, sulama kabı, merdiven, kütük ve elma da oradandır (`app/tools/props`). Tavuk, boss'lar, kümes ve ağaçlar bizimdir: tavuğun tüyleri tek tek dizilir (`feathers`, `cover`). Kalkan modeli Kay Lousberg'in [KayKit Adventurers](https://github.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0) paketindendir (CC0; kırmızısını maviye çevirdik). Enerji kubbesi nojoule'ün [energy-shield](https://github.com/nojoule/energy-shield) gölgelendiricisidir (MIT, lisansı `app/addons/nojoule-energy-shield` içinde): ticari kullanım serbesttir, lisans metni oyunla birlikte durmalıdır.

## İfadeler ve sohbet

- Maçta 8 tavuk yüzünden biri gönderilir, tavuğun üstünde belirir. Liste iki yerdedir: `internal/match/talk.go` ve `app/talk.gd`; resimler `app/emotes/`. Bota da gönderilir, bot bazen karşılık verir.
- Yazılı sohbet yalnızca iki insan arasındadır. En çok 80 karakter; oyuncu başına arka arkaya 4, sonra 1,5 saniyede bir ileti.
- **Yazışma yalnızca maç odasının belleğindedir**, veritabanına ve kayıtlara yazılmaz. Maç bitince iki ekrandan da silinir. Sunucu onu, son anda yazılan da şikâyet edilebilsin diye oda kapanana kadar (1 dakika) tutar.
- Küfür, link ve telefon numarası yıldızlanır (`internal/words`). Aynı liste kötü kullanıcı adlarını ve profil isimlerini reddeder.
- **Engelle:** o maçta konuşma biter, iki oyuncu bir daha rastgele eşleşmez. Arkadaş odasında karşılaşırlarsa sohbet kapalıdır. Engel Ayarlar'daki "Engellediklerim" listesinden kalkar.
- **Şikâyet et:** oyuncuyu engeller ve o maçın yazışmasını 90 gün saklar.
- Sohbeti ilk açan oyuncu kuralları kabul eder. Kural kabulü, süzgeç, şikâyet, engelleme ve uygulamadan hesap silme mağazaların şartıdır ([Google Play](https://support.google.com/googleplay/android-developer/answer/9876937), [App Store 1.2 ve 5.1.1](https://developer.apple.com/app-store/review/guidelines/)).

### Şikâyetler

Yeni şikâyet `ORDEK_REPORTS_TO` adresine mail olarak haber verilir ve yönetim panelinin ilk sayfasında bekler. Mağazalar makul sürede bakılmasını bekler. Sohbeti kapatılan oyuncu ifade gönderebilir, yazamaz.

## Yönetim paneli

`https://flaptrap.site/admin/` (`internal/admin`) yalnızca işletenindir. Kurulumu: [DEPLOY.md](DEPLOY.md).

- **Bugün:** süren maçlar, katılanlar ve bekleyen şikâyetler; yazışma okunur, sohbet kapatılır ya da şikâyet kapatılır.
- **Oyuncular:** ad ya da e-postayla arama. Oyuncunun sayfasında ligi, cüzdan hareketleri ve hakkındaki şikâyetler durur. Bakiyesi değiştirilir (bir seferde en çok 10.000), sohbeti ya da hesabı kapatılır ve yeniden açılır.
- **Kasa:** son 30 günde satılan İnci paketleri, satın almalar, iadeler ve panelden verilenler.
- Kapatılan hesap her cihazdan çıkar, yeniden giremez ve sıralamada görünmez; hiçbir şeyi silinmez.
- Giriş, `admin` kullanıcı adı, en az 16 karakterlik şifre ve doğrulama uygulamasının koduyla olur; üçü birden doğru olmalıdır. Uygulama, şifreyle yapılan ilk girişte panelde kurulur; kurulana kadar panelin başka hiçbir sayfası açılmaz. Kod bir kez geçer, bir IP 10 denemeden sonra dakikada 1 dener, oturum 12 saat sürer ve sunucu yeniden başlayınca kapanır. Şifre ayarlı değilse panel yoktur.
- Sayılar yalnızca sunucudaki maçları kapsar; telefonda bota karşı internetsiz oynananlar bilinmez.

## Bildirimler

Oyuncu oyundan çıkmışken maç onu beklediğinde telefonuna haber gider. İki durum vardır:

- **Arkadaşın geldi:** oda açan oyuncu linki göndermek için çıkmış, arkadaşı odaya girmiştir. Biri dönünce öbürü çıkmışsa ona da gider.
- **Sıra sende:** maç başlamış, sıra telefonu başka uygulamada olan oyuncuya gelmiştir.

Bir oyuncuya bir odada maçtan önce en çok bir, maçta en çok bir bildirim gider. Dokununca oyuncu odasına döner. Hatırlatma ya da reklam bildirimi yoktur. İzin, oyuncu ilk kez arkadaş odası açtığında sorulur. Kurulum: [PUSH.md](PUSH.md).

## Gelir

Karar 25 Aralık 2026'da verildi. Cüzdan, Ekmek kırıntısı, mağaza ekranı, İnci satışı, reklamsız paket ve reklamların kodu hazır. İnci satışı mağazalarda ürünlerin açılmasını ([STORE.md](STORE.md)), reklamlar oyunun kendi AdMob kimliklerini bekliyor ([ADS.md](ADS.md)).

- **İki para:** *Ekmek kırıntısı* (oyun parası) oynayarak ve ödüllü reklamla kazanılır. *İnci* (özel para) yalnızca gerçek parayla satılır.
- **Kazanç:** kazanan 20, kaybeden 8 Ekmek kırıntısı alır, 24 saatte en çok 300. Maçı bırakan ya da süresi üç kez dolan almaz. Sayılmayan maç (bkz. Oyuncu ve ligler) kazandırmaz. Online'da gelen bota karşı da kazanılır; menüdeki bot maçı telefonda oynandığı için kazandırmaz. Sayılar `config/cosmetics.json` içinde, `earn` altındadır.
- **Kozmetikler** İnci ile alınır, satılık VS arka planları dahil. 5 tavuk 200 ile 350, 6 renk 80 ile 150, 6 yüz 60 ile 120, 14 şapka 60 ile 200, 8 desenli ve 18 bayraklı fular ile papyon, çan ve madalya 40 ile 120, 16 VS arka planı 80 ile 150 İnci. Birkaç basit eşya Ekmek kırıntısıyla alınır: dokuz tavuk rengi (300 ile 600) ile Dede ve Pala Usta yüzleri (300). Her eşyanın para birimi (`currency`) ve fiyatı (`price`) `config/cosmetics.json` içinde durur; İnci fiyatları satış başlayana kadar taslaktır. Dosya değişince uygulamadaki kopyası da değişir ve sunucu yeniden başlatılır.
- **Ödüllü reklam:** oyuncu isterse izler, Ekmek kırıntısı alır. Video başına 25, 24 saatte en çok 5 video (öneri, onay bekliyor).
- **Geçiş reklamı:** 5 maçta bir, yalnızca maç bittikten sonra. Bota karşı maç da sayılır. Sayı sunucu ayarıdır, sürüm çıkmadan değişir.
- **İnci paketleri:** 100, 250, 550 ve 1200 İnci (`packs`). Türk lirası fiyatı mağazalarda belirlenir; önerilen 29,99, 69,99, 139,99 ve 279,99 ₺ (onay bekliyor).
- **Reklamsız paket:** İnci ile bir kez alınır (300, onay bekliyor; `ads.free`), geçiş reklamını kaldırır, hesaba bağlıdır. Ödüllü reklam isteğe bağlı kalır.
- **Satılmaz:** maçı ya da ligi etkileyen hiçbir şey.

Sunucuda (`internal/store/wallet.go`):

- Cüzdan sunucudadır, uygulama yalnızca gösterir. Her artış ve azalış bir deftere yazılır (`wallet_entries`: oyuncu, para birimi, miktar, sebep, tekil kaynak kimliği); bakiye `players` tablosundadır ve defterin toplamıyla tutar.
- Tekil kaynak kimliği aynı ödemenin ya da aynı reklam ödülünün iki kez yazılmasını engeller.
- Eşya alımı tek veritabanı işlemidir: bakiye denetlenir, düşülür, `player_items` satırı eklenir.
- İnci ancak mağaza makbuzu sunucuda doğrulanınca, reklam ödülü ancak reklam ağının sunucuya imzalı bildirimiyle yazılır. İade edilen ödeme geri düşülür; İnci harcanmışsa bakiye eksiye iner ve sonraki alım önce borcu kapatır. Alınan eşya geri alınmaz.

## Yaklaşımlar

**Motor**
- **Godot 4.8 (seçildi):** `pirateria-godot` ile aynı araçlar. Sahne dosyaları metin olduğu için depoda okunup değiştirilebilir.
- Unity: hazır 3D paketi çok, ama projede yeni bir araç seti demek.
- Flutter: 3D için uygun değil, elendi.

**Reklam ve satın alma (Godot)**
- Ödüllü reklam: [Poing Studios AdMob](https://github.com/poingstudios/godot-admob-plugin), Android ve iOS.
- Satın alma: Android'de Godot Vakfı'nın [Google Play Billing](https://github.com/godot-sdk-integrations/godot-google-play-billing) eklentisi, iPhone'da giriş penceresi için zaten kullanılan [GodotApplePlugins](https://github.com/xibbon/GodotApplePlugins) (StoreKit 2). Önce düşünülen godot-iap üçüncü bir eklenti olurdu.
- Sunucu doğrulaması: Pirateria'nın `purchase` ve `admob` paketleri örnek alındı.
- **Erken kontrol:** oyunun kalanı yapılmadan önce ikisi gerçek bir Android telefonda ve iPhone'da test ürünü ve test reklamıyla denenir. Takılırsa motor kararı o noktada yeniden konuşulur.

**Canlı bağlantı**
- **HTTP yayını (SSE) + POST (seçildi):** sunucu her değişiklikte maçın tam halini gönderir. Kopan oyuncu yeniden bağlanınca kaldığı yerden görür. Sunucu 3 saniyede bir ses verir; uygulama 7 saniye bir şey duymazsa bağlantıyı ölü sayıp yeniden kurar, çünkü Wi-Fi'dan mobil veriye geçen telefona koptuğu haber verilmez. Go'nun standart kütüphanesi yeter.
- WebSocket: sıra tabanlı oyunda ek fayda getirmiyor, bir bağımlılık ekliyor.

## Sunucu

- Kurallar `internal/duel` içinde, dış dünyaya dokunmaz.
- Odalar ve süreler `internal/match`, HTTP `internal/api`.
- Son sözü sunucu söyler; uygulama yalnızca niyet gönderir (`seq` + hedef kare).
- Maç bilgisindeki `boss` hangi boss olduğunu (`kind`), yerini (`at`, tahtada değilse -1), vuruştan sonra duracağı yeri (`goal`), vuracağı kareleri (`danger`, boşsa daha seçmedi), kaç hamle sonra vuracağını (`wait`) ve boss'ların kırdığı kareleri (`broken`) söyler. Vuruş izlenirken hamle süresi işlemez.
- `items` tahtadaki güçlerdir (`kind`, `at`); `bales` saman balyalarının kareleridir; `shield` her koltuğun kalkanıdır (0 yok, 1 bekliyor, 2 açık), `wings` kanadının olup olmadığıdır.

| Çağrı | İş |
|---|---|
| `POST /v1/auth/code` | E-postaya kayıt (`signup`) ya da yeni şifre (`reset`) kodu yollar |
| `POST /v1/auth/register`, `/login`, `/reset` | Kayıt, giriş, yeni şifre; oturum anahtarını verir |
| `POST /v1/auth/with/{google,apple}` | Google ya da Apple kimlik belgesiyle giriş ve kayıt |
| `POST /v1/auth/logout` | Oturumu kapatır |
| `GET /v1/me` | Profil: isim, görünüm, sahip olunanlar, lig, maç sayıları |
| `PUT /v1/me` | İsmi ve görünümü değiştirir |
| `DELETE /v1/me` | Hesabı ve ona ait her şeyi siler; onay için kullanıcı adı yazılır |
| `PUT /v1/phone` | Bu oturumun bildirimlerinin gideceği telefonu (`platform`, `token`) yazar |
| `GET /v1/blocks`, `DELETE /v1/blocks/{ad}` | Engellenenler; engeli kaldırma |
| `POST /v1/shop` | Bir eşyayı (`slot`, `id`) listedeki fiyatıyla alır |
| `POST /v1/purchases` | Uygulama mağazasında ödenen İnci paketini mağazaya sorup hesaba yazar |
| `GET /v1/leaderboard` | Dünya sıralamasının ilk 100'ü |
| `GET /v1/matches` | Oyuncunun sunucudaki son 50 maçı: `mode`, `won`, `rival` (botta boş), `at` |
| `GET /admob/ssv` | Google izlenen ödüllü reklamı imzalı bildirir |
| `GET /app-ads.txt` | Reklamları satan AdMob hesabını söyler |
| `GET /`, `/destek`, `/gizlilik`, `/sartlar`, `/hesap-silme` | Web sayfaları (`internal/api/pages`); İngilizceleri `/en`, `/en/support`, `/en/privacy`, `/en/terms`, `/en/delete-account` |
| `/admin/` | Yönetim paneli |
| `GET /j/{kod}` | Davet linkinin sayfası |
| `GET /v1/cosmetics` | Kozmetik listesi |
| `POST /v1/rooms` | `mode`: `friend` oda açar, `online` ve `ranked` rakip arar, `bot` sunucuda bot maçı başlatır |
| `POST /v1/rooms/{kod}/join` | Arkadaşın odasına girer |
| `GET /v1/rooms/{kod}/stream` | Maçı canlı izler |
| `POST /v1/rooms/{kod}/moves` | Hamle yapar |
| `POST /v1/rooms/{kod}/say` | Yazı (`text`) ya da ifade (`emote`) gönderir |
| `POST /v1/rooms/{kod}/block`, `/report` | Rakibi engeller; sohbeti şikâyet eder |
| `POST /v1/rooms/{kod}/leave` | Bırakır; maç başladıysa hükmen kaybedilir |

## Oyuncu ve ligler

- Oyuncular PostgreSQL'de durur (`internal/store`), şema sunucu açılırken güncellenir.
- Bota karşı hesapsız oynanır. Online, arkadaş ve dereceli maç hesap ister.
- Hesapta iki isim vardır: **kullanıcı adı** tavuğun adıdır, benzersizdir ve rakipler onu görür; **profil ismi** serbesttir. Kayıtta yalnızca tavuğun adı sorulur, profil ismi onunla aynı başlar ve Ayarlar'dan değişir.
- Dünya sıralaması herkes için tektir: önce lig, sonra puan, sonra galibiyet. Eşitler aynı sırayı paylaşır. Bir oyuncunun sırası bellekteki puan dağılımından bulunur; başkalarının puanı en çok 10 saniye eskidir (`internal/store/ladder.go`).
- İnsanlar arasındaki ve online bot maçı 5 saniyelik geri sayımla başlar; ekranda iki tavuk, adları ve sıraları, dereceli maçta ligleri görünür.
- Başlangıç eşyaları herkesindir. Satın alınanlar `player_items` tablosunda durur ve yalnızca sahibi giyebilir.
- Ligler: Bronz, Gümüş, Altın, Platin, Elmas. Kurallar ve sayılar `internal/league` içinde:
  - Galibiyet +25, mağlubiyet -20 puan.
  - 100 puanda üst lige çıkılır, artan puan taşınır.
  - Puan önce 0'da durur. 0 puandayken kaybeden bir alt lige 90 puanla düşer.
  - Bronz'dan aşağısı yok, Elmas'ta puan sınırsız artar.
- İki hesabı olan biri kendini yükseltmesin diye:
  - Rakip kendi 3 hamlesini yapmadan bırakırsa kazanan puan, galibiyet ve kırıntı almaz. Bırakan yine puan kaybeder.
  - Aynı iki oyuncunun 24 saatte ilk 5 maçı sayılır (arkadaş maçları dahil), sonrakiler iki tarafa da bir şey yazmaz. Sayım `matches` tablosundadır.
- Maç biterken veritabanı cevap vermezse sunucu kaydı yaklaşık bir dakika boyunca yeniden dener.
- Arkadaş maçı, davet eden ya da gelen başka bir uygulamadaysa ikisi de oyuna dönene kadar başlamaz. Uygulama arka plana geçince canlı bağlantıyı kapatır, sunucu bunu böyle anlar.
- Dereceli maça bot girmez. Online'da 10 saniyede rakip çıkmazsa bot gelir, adı "Bot" yazar.
- Eşleşme şimdilik lige bakmaz; oyuncu sayısı artınca yakın ligler eşleştirilecek.

## Hesap güvenliği

- E-postayla kayıtta önce adrese 8 haneli kod gider, hesap ancak kodla açılır. Doğrulanmamış adresle hesap yoktur.
- Kod 30 dakika, 50 deneme ve tek kullanımlıktır; aynı adrese dakikada en çok bir, günde en çok on kod gider. Tek bir IP bunların çok azını kullanabilir (10 deneme, sonra dakikada 1; 4 kod, sonra 3 saatte 1), yoksa e-postanı bilen biri kodlarını boşa harcatıp seni dışarıda bırakırdı.
- Sunucu bir adresin kayıtlı olup olmadığını söylemez; bunu yalnızca adrese giden mail söyler.
- Şifreler Argon2id ile, kodlar ve oturum anahtarları özet olarak saklanır. Oturum 60 gün kullanılmazsa kapanır.
- Yeni şifre bütün oturumları kapatır ve sahibine mail gider.
- Google ve Apple belgesinin imzası, kime verildiği, süresi ve tek seferlik sayısı (nonce) denetlenir. Doğrulanmış aynı adres var olan hesaba bağlanır.
- Kayıt, giriş ve kod denemeleri IP başına, şifre ve kod denemeleri ayrıca hesap başına sınırlıdır (`internal/api/auth.go`). Hesabın sınırı bir IP'ninkinden çok yüksektir: tek başına kimse sahibini kilitleyemez.

### Saldırıya karşı

- **SQL injection:** bütün sorgular parametrelidir, oyuncunun yazdığı hiçbir şey sorgu metnine girmez.
- **Yavaş bağlantı:** istek 10, cevap 30 saniyede bitmelidir; canlı maç yayını kendi süresini tutar.
- **Oda doldurma:** bir oyuncu art arda 10 oda açar ya da girer, sonra 3 saniyede bir.
- **Giriş seli:** şifre hesabı aynı anda çekirdek başına 2 tanedir; 5 saniyede sıra gelmezse sunucu "doluyum" der, bellek dolmaz.
- **E-posta seli:** sunucu toplamda saniyede bir kod maili gönderir (100 tanelik pay ile). Şikâyet maili oyuncu başına 10 dakikada birdir (5 tanelik pay ile).
- Bir maçta beklenmeyen hata olursa yalnızca o maç kapanır.
- **Yayına alırken:** dışarıya yalnızca HTTPS vekili açılmalı. Sunucu, yerel ağdan gelen isteğin `X-Forwarded-For` başlığına güvenir; kendi kapısı dışarı açılırsa IP sınırları aşılabilir. Hattı dolduran büyük bir DDoS'u kod durduramaz, bunun için öne Cloudflare gibi bir koruma konur; o zaman vekil gerçek oyuncu adresini başlığın sonuna yazmalıdır.

## Uygulama

- `app/` bir Godot 4.8 projesidir, çizim için Compatibility (OpenGL) kullanır. Dikey ekran.
- Bota karşı maç telefonda, internetsiz oynanır. Bu maçta hamle süresi yoktur. Kurallar bu yüzden `app/duel.gd` içinde de var; asıl kaynak `server/internal/duel`.
- Online maçta kurallara yalnızca sunucu karar verir.
- Modeller koddan üretilir: `app/tools/bake.gd`; boss ve güçlerin küçük resimleri: `app/tools/portraits.gd`; sesler: `app/tools/sounds.py`.
- Uygulama ikonu Beko'nun resmidir (`app/icon.png`, `app/launcher`). Android ikonu yuvarlak kestiği için resim orada biraz küçüktür, kanatlar ve isim kesilmez.

### Google ve Apple ile giriş

- **Google, Android:** Google'ın kendi penceresi açılır (Credential Manager). Kodu `app/addons/google_sign_in` içindedir, her dışa aktarmada Android sürümüne eklenir. Yeni oyuncu ardından tavuğunun adını seçer.
- Google Cloud'da iki kimlik gerekir:
  - **Android:** paket adı `com.berkanyldrim.flaptrap` ve imzanın SHA-1'i. Kodda yazmaz. Play Store imzası için ikinci bir tane açılır.
  - **Web application:** kimliği `flaptrap/google_client_id` ayarına ve sunucuda `ORDEK_GOOGLE_CLIENT_IDS` değişkenine yazılır. Gizli anahtarı (client secret) kullanılmaz.
- **Google, iPhone:** Google'ın sayfası telefonun giriş penceresinde açılır. iOS türünde üçüncü bir kimlik ister ([IOS.md](IOS.md)).
- **Apple:** eklentinin yeni sürümünü bekliyor, App Store'dan önce gerekir ([IOS.md](IOS.md)). Android'de ayrıca sunucuda bir web sayfası gerekir.
- Kimlikler yazılana kadar düğmeler görünür ve girişin henüz açılmadığını söyler.

## Sıra

1. ~~Sunucu: kurallar, bot, arkadaş odası, süre, yeniden bağlanma, kozmetik listesi~~
2. Uygulama: ~~3D tahta, parçalı tavuk, bota karşı maç~~; ardından gerçek telefonda reklam ve satın alma kontrolü
3. ~~Uygulamada arkadaşla maç~~
4. ~~Rastgele eşleşme, kalıcı hesap ve veritabanı, ligler~~
5. ~~Hesaplar, davet linki, VS ekranı, dünya sıralaması~~
6. ~~Temalar ve VS arka planları~~
7. ~~Uygulamada Google ve Apple düğmeleri, Android'de Google girişi~~; ~~iPhone'da Google girişi~~, Google ve Apple kimlikleri, Apple girişi, iPhone'da davet linki
8. ~~İfadeler, maç sohbeti, engelleme ve şikâyet, uygulama içinden hesap silme~~, ~~Google Play'in istediği hesap silme sayfası~~ (`https://flaptrap.site/hesap-silme`)
9. ~~Cüzdan, Ekmek kırıntısı, mağaza ekranı~~
10. ~~Tahta arena, boss, kazanma sahnesi, ördek yerine tavuk~~, ~~oyunun yeni adı, ikonu ve arayüzü~~; ibik çeşitleri
11. ~~Reklamlar, iOS derlemesi ve sunucu kurulumunun hazırlığı~~; İnci satışı ve reklamsız paket (bkz. Gelir), reklam kimlikleri, sunucunun yayına alınması ([DEPLOY.md](DEPLOY.md)), yayın

İlk sürümde yok: maç dışı sohbet, klan, bölümler, özel güçler.
