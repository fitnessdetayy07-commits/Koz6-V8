# KÖZ 6 • Gün Batımı

1–4 kişilik orman kampı ve hayatta kalma oyunu. Windows 64 bit ve Godot 4.8. Üç boyutlu modeller ve yüzey haritaları oyun paketine gömülüdür.

## Hızlı başlangıç

- B veya F4 ile çekiç menüsünü aç. Yapı, Kamp veya Donanım bölümünden parçayı seç. Kırmızı yazı eksik malzemeyi gösterir. Seçim sırasında malzeme harcanmaz.
- Temel için düz, boş bir alana bak. Duvarlar temelin kenarına oturur. Üst kat için temele yaklaş ve Merdivenli kat seç. R ile yönü çevir. Yeşil önizlemede sol tıkla kur. Sağ tık veya Esc ile iptal et.
- Çekiç elinde değilken sağ tıkla baktığın ateş, çadır, sandık veya yapının işlemlerini aç. Bir parçayı sökmek için aynı düğmeye iki kez bas. Karakter sekmesinde alet bakımı ve diğer komutlar var.
- E hızlı kullanım, Tab zanaat, H temel kontroller. Çok oyunculuda menü açıkken dünya çalışmaya devam eder.

## Atlas • 2 × 2 km

Host ile başla. L arazi haritasını açar ve kapatır. Açık renk çizgi kuzey patikasıdır. Her kare 200 m. Soru işaretleri yaklaşık hedefleri gösterir. Kaza alanına ve ormancı kulübesine 19 metre kala isimleri görünür. E ile etkileşime gir. F5 sunucudaki dünyayı kaydeder. Aynı sürümü kullanan oyuncular katılabilir. Keşifler oyuncuya özeldir. Kapı, çekmece ve alınan malzemeler ortaktır.

Önceki 200 × 200 m kamp merkezi yerinde kalır. Çevredeki 50 × 50 m parçaların yükseklik verisi ve bitki dağılımı işçi iş parçacıklarında hazırlanır. Sahneye ekleme ve çarpışma ana iş parçacığında yapılır. Ani konum değişikliklerinde zeminsiz kalmamak için oyuncunun bastığı parça gerekirse eşzamanlı kurulur. Sunucu bütün oyuncuların çevresini yükler. İstemci kendi yakınını yükler. Eski merkezin ve iki sabit bölgenin ana düğümleri bellekte kalır. F2 gölge ayarı dış arazi görüş mesafesini de değiştirir.

Yeni modellerin üretim dosyası model_source/frontier.py. Godot proje klasöründe hazır GLB ve yüzey dokuları yer alır. Yeni içerik testini proje kökünden godot --headless --script tests/frontier_test.gd ile çalıştırabilirsin.

## Taklitçi

Host olarak kamp kur. Test koruması açıkken açık bir alanda F7 ile hasarsız denemeyi başlat veya durdur. F8 normal hasarı açıp kapatır. Deneme dışında Taklitçi ilk gece ve sonraki gecelerin bir kısmında belirir. Gruptan uzak kalan oyuncuyu seçer. Tek başına oynarken senin görünümünü kullanır.

Arkadaşının duruşunu kopyalayan beşinci kişinin önündeki meyveler yemdir. Üç çizgili izlere dikkat et. Kalabalığa veya yanan ateşe dön. Gece ışık tutarak, yakın dövüşle veya okla geri püskürtebilirsin. V düdük çalar. Taklitçi iki düdük arasındaki süreyi taklit edebilir.

### İsteğe bağlı ses paylaşımı

F6 basılıyken sesin 42 metre içindeki oyunculara canlı iletilir. Bu konuşmalar taklit için saklanmaz.

Taklit izni her oda girişinde kapalıdır. F2’den izin verirsen F9’u basılı tutarak en fazla iki saniyelik bir örnek gönderebilirsin. Taklitçi 2–3 oyun günü gözlemden sonra son örneği kendi konumundan biraz daha kalın bir sesle çalabilir. Yeni cümle üretmez. İzni F2’den geri alabilirsin.

Oyun ses kaydını diske yazmaz. Son kayıt sunucunun belleğinde tutulur. İzni kaldırmak, bağlantıyı kesmek veya oturumu kapatmak bu kaydı siler. Önceden iletilmiş ses geri alınamaz. Ses trafiği şifrelenmez. Güvendiğin kişilerle yerel ağda kullan. Tüm oyuncular aynı sürümü açmalı.

## Vadi güncellemesi

Kampın ilk 11 metresi düz kalır. Yamaçlar ve sırtlar dünya tohumuyla üretilir. Arazi çizimi, çarpışmalar ve yapı yerleşimi aynı yükseklik haritasını kullanır. Kurtların patileri ve diğer oyuncuların adımları eğime uyum sağlar. Balta tutuşu ve manşetler yenilendi.

Forward+ kullanırken F2 ile yüksek gölge kalitesini seçerek hacimsel sisi açabilirsin. Düşük ayarda bu efekt kapanır.

4096 × 4096 orman zemini haritası ve manşet modeli kaynak pakette hazırdır. Bunları yeniden üretmek için model_source klasöründe Python, NumPy, SciPy ve Pillow ile duff.py ve tailoring.py çalıştırılabilir.

## Ultra grafik güncellemesi

F2 ile gölge kalitesini değiştirebilirsin. Bu ayar çam ve otların ayrıntı mesafesini de değiştirir. Yüksek seçenekte otlar 42 metreye, düşükte 28 metreye ve gölgeler kapalıyken 17 metreye kadar görünür. SSAO için Forward+ gerekir.

Rüzgâr çamları, otları, yağmuru ve dumanı etkiler. Islak zeminde yağmur halkaları belirir. Dönüş ve iniş sırasında el ve alet hareketleri nişan doğrultusundan bağımsızdır. Taş baltayı Tab menüsünden üret. U ile yükselt ve K ile tamir et.

## Malzeme sandığı

Sol önündeki ahşap sandığa yaklaş, nişangâhı kapağa getir ve E tuşuna bas. Ortak sandığı ilk açan oyuncu malzemeleri alır. Kullanılan sandık kayıt yüklendiğinde de boş kalır ve tekrar görünmez. Sandığı üretmek için model_source klasöründe NumPy, Pillow, SciPy ve DejaVu Sans Bold ile `python chest.py` çalıştır.

## Kaya sürümü

Başlangıçta sağ ön taraftaki granit kayaya yaklaş ve sol tuşla vur. Kazmayla iki, baltayla üç vuruş gerekir. Yerdeki taşları E ile topla. Tüm kırılabilir kayalar aynı modeli kullanır. Yüksek ayarda 18 metreden sonra daha düşük ayrıntılı sürüm görünür. Modeli yeniden üretmek için NumPy, SciPy, Pillow ve VTK 9.3 kurulu bir ortamda model_source klasöründe `python outcrop.py` çalıştır.

## Çam sürümü

Başlangıçta karşındaki çam ve ormandaki bazı ağaçlar yeni modeli kullanır. Yakında yüzey kökleri ve yosunlu zemin görünür. Yüksek ayarda 23 metreden sonra daha az üçgenli model devreye girer. Modeli yeniden üretmek için model_source klasöründe `python pine.py` ve `python pine.py --far` komutlarını çalıştır.

- Oyuncunun eldivenleri, balta, kazma, kılıç ve yay birinci şahıs kamerasından görünür. Kampçı modelinin tamamını ana menüde ve diğer oyuncularda görebilirsin.
- Tab ile zanaatı aç. Seçili tarifin büyük modelini sol tuşla sürükleyerek döndür. Küçük liste ve çanta simgeleri iki boyutlu kaldı.
- Çadırda dikişler, bağlantılar, yataklar, fener ve fide kasası bulunur. Izgaradaki et piştikçe model değiştirir.
- Model kütüphanesi art/field.glb dosyasındadır. Bu dosya ayrı parçalardan oluşur. Bütün kütüphaneyi tek sahnede açtığında parçalar üst üste görünür. scripts/models.gd bunları oyuna yerleştirir.
- Godot, modeli doğrudan içe aktarır. Geometri ve doku üretimini değiştirmek istersen model_source klasöründe NumPy, SciPy ve Pillow kurulu bir Python ile python make.py çalıştırabilirsin. Bu işlem art/field.glb dosyasını yeniden üretir. Elle değiştirdiysen önce yedekle.
- Bu sürümün Windows paketini kullanırken aynı oturumdaki tüm oyuncular aynı sürümü açmalı. Test koruması ve önceki kayıt konumu korundu.

## Özel keşif modu

F3 ile açıp kapat. Çok oyunculu oyunda önce sunucu F3'e basar, ardından katılmak isteyen oyuncular kendi F3 tuşuna basar. Sunucu kapattığında herkes önceki F8 ayarına döner. Özel mod kayıt yüklenince kapalıdır.

- L ile haritayı aç. Bir noktaya tıkla veya 1 ile ana kampa, 2 ile kaza alanına, 3 ile ormancı kulübesine git. L veya Esc ile kapat.
- Shift ve yön tuşlarıyla beş kat hızlı koş. Can, tokluk, su, ısı ve dayanıklılık dolu kalır.

## Sınırsız test kampı

Ana menüde **Test kampı · Sınırsız** seçip yeni kamp kur veya test kaydını aç. Katılan arkadaşlar da aynı kaynaklarla başlar. Hayatta kalma kaydı ayrıdır.

- B ile inşa et. Malzemeler kullanıldıkça 99 adede tamamlanır. Çadır ve tezgâh için kamp ateşi gerekmez. Yerleşim, zemin desteği, çarpışma ve sökme kuralları geçerlidir.
- Tab ile **Hemen al** düğmesini kullan. Üretim ücretsizdir, sıra ve tezgâh gerektirmez. Ekipman hazır gelir. Ağırlık sınırı yoktur ve anında üretim TP kazandırmaz.
- Yanan ateşe bakıp sağ tıkla. Boş ızgaraya et veya alabalık koyabilirsin.
- F8 ile korumayı kapatıp hasarı dene. Koruma açıkken göstergeler dolu kalır. Malzeme desteği her iki durumda da sürer. Keşif açıksa önce F3 ile kapat.
- F3 ve L ile keşif ve haritadan ışınlanma seçeneklerini kullan. Sınırsız malzeme için keşfi açman gerekmez.

## Hayatta kalma kampı

Başlangıç noktasının solundaki sandıktan E ile 4 demir cevheri, 3 kömür, 2 deri ve 1 deri şerit alırsın. Mor çiçekler 3 lif ve 3 şifalı ot verir. Çam ve kütüklerden aldığın 3 lif kendiliğinden stoklara eklenir. Lif sayısı sağ altta görünür.

## Kamp güncellemesi

Ateşe veya çadıra bakınca etkileşim tuşları görünür. H ile tuş listesini aç. Sağ altta özel malzemelerin ve kalan sürelerin görünür. Aynı sunucuya katılan herkes bu sürümü kullanmalı.

| Tuş | Kullanım |
|---|---|
| F | Odunu kuru dal olarak yak. Ateşe 18 saniye ekler. |
| G | Ateşte yaş odun yak. Büyük kütüklerden gelir. 48 saniye ekler, ısı ve ışık düşer, duman artar. |
| T | Çamdan gelen reçineli odunu yak. 65 saniye ekler, en güçlü ışığı ve ısıyı verir. |
| Y | Kayadan çıkan düz taşı ateşte ısıt. Çantanda 120 saniye korur. Çadırda aynı tuşla yatağa bırak veya geri al. Soğuyunca tekrar ısıtabilirsin. |
| R | Sönmüş ateşten iki kül topla. Yeniden yakmak için yakıt ekle. |
| G | Çadıra bakarken bir külle bahçeyi gübrele. 45 saniye sonra aynı tuşla üç meyve al. |
| J | Yaralıysan bir kül ve bir suyu oyun içi sabuna dönüştürüp 25 can kazan. |
| V | Ahşap düdüğü çal. Ses 240 metreye kadar duyulur. Tekrar kullanmak için 4 saniye bekle. |
| E | Izgaraya et koy veya geri al. Kuru dalda 8. saniyeden itibaren kızarır, 18. saniyede yanar. Yaş odun daha yavaş, reçineli daha hızlı pişirir. |
| 2 / 6 | Kızarmış et 65 tokluk verir, gücü doldurur ve 45 saniye koşu maliyetini azaltır. Yanmış et 9 tokluk verir ve 20 su götürür. |

İlk ateş 40 saniye yanar. Son eklediğin yakıt ateşin niteliğini belirler. Sönünce pişirme durur. Geceyi uyuyarak geçtiğinde ateş, taşlar ve bahçe 60 saniye ilerler. Çantada veya yatakta sıcak taş varsa sabah ısı 90 yerine 100 olur. Sunucunun çadır kaydı ateşi, ızgarayı, bahçeyi ve yataktaki taşı da saklar.


## Açılış

- Windows 64 bitte Koz6-Atlas.exe dosyasını çalıştır. Oyun verileri dosyaya gömülüdür. Godot kurulumu gerekmez. Dosya dijital imzasızdır.
- Kaynak paketi için Godot 4.8 proje yöneticisinde project.godot dosyasını içe aktar ve F5'e bas. Standart Windows export şablonların varsa Proje > Dışa Aktar menüsünde Windows Desktop ön ayarı hazırdır.
- Tek başına oynamak veya sunucu açmak için Host seç. Arkadaşların aynı sürümde Join ile sunucunun yerel IPv4 adresine bağlansın. Windows'ta ipconfig komutunda etkin ağ bağdaştırıcısına bak. 127.0.0.1 aynı makine içindir. UDP 7777 erişimi gerekir. Farklı evlerden bağlantı için ortak bir sanal LAN veya erişilebilir bir sunucu adresi gerekir. Otomatik NAT geçişi, sunucu devri ve hesap sistemi yoktur. Güvendiğin kişilerle oyna. Hareket istemciye dayanır.

## İlk gecen

1. Başlangıçta yerdeki üç odun ve iki taşı aynı oyuncu toplasın. Biraz ileride çiğ et, meyve ve su şişesi var.
2. C ile ateşin konumunu seç. Yeşil önizlemeyi sol tıkla onayla. Kırmızı olursa ekrandaki gerekçeyi kontrol et. Engellerden uzaklaş veya eksik malzemeleri topla. Sağ tıkla iptal edebilirsin.
3. Ateşe bakıp E ile eti bırak, tam kıvamında uyarısında E ile al. 2 ile ye. Ateşin dört metre yakınında ısınır ve can kazanırsın. Kurtlar ateşin çevresinden uzaklaşır.
4. Çamı dört, kayayı üç, yerdeki büyük kütüğü iki balta darbesiyle parçala. Düşen kaynakları E ile topla. Darbeler arasında yaklaşık yarım saniye bekle. Dayanıklılığın azalırsa durup dinlen.
5. Ateş kurulduktan sonra beş odunla B → Kamp → Çadır seç ve sol tıkla yerleştir. Yağmurda ve gece çadırın merkezinde korunursun. Çadıra bakıp E ile doğuş noktanı ayarla. Gece bütün oyuncular çadır yakınında E'ye basarsa sabah olur.
6. Sunucu çadırda E'ye bastığında tek kayıt yuvası güncellenir. Menüde Kaydedilen kampı aç ile geri dön. Dünya tohumu, saat, gün, kaldırılmış kaynaklar, düşen nesneler, yapılar ve sunucunun çantası saklanır. Katılan arkadaşların envanteri, kurtların konumları ve kısmen kırılan ağaçların vuruş sayısı korunmaz. Oturumdan çıkmak kendiliğinden kayıt yapmaz.
7. İlk gece yaklaşık 109 saniye sonra başlar. Bir tam gün yaklaşık 10 dakika 49 saniyedir. Kurdun üç isabetle canı biter ve iki çiğ et düşer. Koruma kapalıyken bayılan arkadaşına yaklaş, yüzünü ona dön ve E'yi iki saniye basılı tut. 25 saniye içinde yardım gelmezse karakter çantasını kaybederek son doğuş noktasında uyanır. Tek oyunculu oyunda bekleme dört saniyedir.

## Tuşlar

| Tuş | İşlem |
|---|---|
| WASD, fare | Yürü ve bak |
| Shift + ileri, Ctrl, Boşluk | Koş, eğil, zıpla |
| Sol tık | Balta vur veya inşayı onayla |
| Sağ tık | İnşayı iptal et |
| E | Topla, pişir, dinlen veya basılı tutup arkadaşını kaldır |
| H | Kontrol panelini aç veya kapat |
| 4 | Baltayı kuşan veya kaldır |
| 5 veya C / B | Ateş / inşa menüsü |
| Tab / Z / I | Zanaat ekranını aç veya kapat |
| 1 / 2 / 3 | Meyve ye / pişmiş et ye / su iç |
| M / F11 | Sesi aç veya kapat / tam ekran |
| Esc | Zanaatı kapat, inşayı iptal et veya fareyi bırak |

Göstergelerin yüksek olması iyidir. Güç dayanıklılığı ifade eder. Zanaat açıkken dünya akmaya devam eder. Pusula başlangıcı, ardından en yakın çadırı veya ateşi gösterir. Baygın arkadaş varsa yardım önceliklidir.

## Zanaat

Kamp içindeyken Tab tuşuna bas. Yiyecek ve suyu sağdaki yeşil yuvalara tıklayarak tüketebilirsin. Esc veya sağ üstteki kapatma düğmesiyle geri dön. Menü açıkken dünya durmaz. Üretim sürerken menüyü kapatabilirsin.

| Tuş | İşlem |
|---|---|
| Q / E | Kategori değiştir |
| F | Favoriye ekle veya çıkar |
| R | Üretilebilir, favori ve tüm tarifler arasında geç |
| Shift | Seçili tariften mümkün olan en fazla adedi üretime al |
| Enter | Arama kutusundan çık |

### İlk üretim

1. Çamı kes veya kütüğü parçala. Sert odun ve 3 lif çantana girer. Yerdeki odunu E ile al.
2. İki taş topla. Tab ile atölyeyi aç ve Taş Balta tarifini seç. Bir odun, iki taş ve iki lif harcarsın. Yeni balta ağaç ve kütükleri iki kat güçlü keser.
3. Kayayı kırarak 4 cevher ve 3 kömür kazan. Demir Külçe tarifinden iki adet üret. Kazma için ayrıca bir sert odun ve bir deri şerit gerekir. Kurt avı iki deri ve bir şerit verir.
4. Üretim sırasında oyuna dönebilirsin. Ürün bitince çantana girer. Bir sonraki tarifi gerektiğinde tekrar Tab ile aç.

### Tarifleri bulma ve üretim sırası

Arama kutusu ürün adını, etkisini ve malzeme adlarını tarar. Türkçe karakterleri yazmadan da arayabilirsin. Tarif ayrıntısındaki bir malzemeye tıkla. Üretilebiliyorsa tarifini açar. Doğadan geliyorsa nerede bulacağını söyler. Bir kategoriye tekrar tıklayarak bütün tariflere dönersin. Favoriler aynı cihazda saklanır.

Bir etkin iş ve üç bekleyen iş için yer var. Maliyetin tamamı sıraya eklerken ayrılır. Aynı işteki ürünler birlikte teslim edilir. Son işi iptal et düğmesi en son eklenen işi siler ve malzemelerini geri verir. Sıranın üstüne gelerek tüm işleri görebilirsin. Sunucu çadırda E ile kaydettiğinde kendi sırasını, malzemelerini ve ustalığını da kaydeder. Diğer oyuncuların ilerlemesi o oturumla sınırlıdır.

Ürün başına 10 tecrübe puanı kazanırsın. Her 50 puanda bir ustalık seviyen artar. Her seviye üretim hızına %5 ekler. En yüksek seviye 10. Fırın ayrıca %25 hız sağlar. Süre, işi sıraya aldığın anki hıza göre hesaplanır.

### Ekipman ve tüketim

| Grup | Kullanım |
|---|---|
| Aletler | Taş balta ve demir kazma ilgili hedefe iki kat güçlü vurur. Halat, şerit, külçe ve çelik diğer tariflerde kullanılır. |
| Silahlar | Kurt yakınında sol tıkla kılıç kullan. Yayı ürettikten sonra hedefe bak ve X ile bir av oku at. Menzil 24 metre. İki silah da 2 hasar verir. |
| Zırhlar | Kalkan, deri göğüslük ve bileklik ısırık hasarını sırasıyla 4, 5 ve 2 azaltır. Etkileri toplanır. |
| İnşaat | Bir kalas ve iki odunla B → Kamp → Çadır üzerinden çadır kur. Kalasın yoksa beş odun gerekir. Fırın otomatik üretim hızlandırıcısıdır. |
| Hayatta kalma | Meşale gece kendiliğinden yanar. Kül ve liften yapılan sargı 20 can verir. |
| Simya | Meyve toplarken şifalı ot da alırsın. İksir 50 can verir. Orman özütü gücü doldurur ve 60 saniye koşu maliyetini düşürür. |

Altın çerçeveli ekipman otomatik etki eder. Sargı, iksir ve özütü zanaat ekranının sağındaki yeşil yuvalara tıklayarak kullan. Atölye açıksa oyun devam eder. Aynı ağ oturumunda herkes aynı sürümü kullanmalı. KÖZ 6 kayıt konumu korunur. Eski sürüme döneceksen ilk kayıttan önce yedek al.

## Kaynak kod ve testler

Ana sahne scenes/main.tscn, oyuncu scripts/player.gd, dünya scenes/world/forest_generator.gd ve sunucu network/network_manager.gd dosyalarındadır. İnşa, hayatta kalma ve gün döngüsü scripts altında, menü ve çanta ui altında, ortam sesleri audio altında yer alır. Gölgeler 76 metre ile sınırlıdır. Otlar ve çam yaprakları MultiMesh ile gruplandırılır.

Godot komutunu kendi çalıştırılabilir dosyanın yoluyla değiştirebilirsin. Kaynak klasöründe testlerde PASS satırlarını kontrol et.

~~~sh
godot --headless --script res://tests/model_test.gd
godot --headless --script res://tests/practice_test.gd
godot --headless --script res://tests/workshop_click_test.gd
godot --headless --script res://tests/workshop_test.gd
godot --headless --script res://tests/camp_test.gd
godot --headless --quit-after 1800 --script res://tests/hud_test.gd
godot --headless --quit-after 1800 --script res://tests/movement_test.gd
godot --headless --quit-after 1800 --script res://tests/test.gd
godot --headless --quit-after 1800 --script res://tests/survival_test.gd
godot --headless --quit-after 1800 --script res://tests/rpc_test.gd
~~~

Dört dünya testi Godot RPC paketlerini bellek içinde taşır. Bu ortamda yerel UDP denemeleri zaman aşımına uğradı. Ayrı cihazlar arasında gerçek ENet bağlantısı doğrulanamadı.
