# KÖZ 6 • Gün Batımı

## Projeyi çalıştır

1. Kaynak ZIP'ini boş bir klasöre çıkar. Godot 4.8 Standard proje yöneticisinde **İçe Aktar** ile bu klasörün project.godot dosyasını seç.
2. Proje açılınca üst sağdaki çizim yönteminin **Forward+** olduğunu kontrol et. İlk çalıştırmada gölgelendiriciler derlenirken kısa süre bekleyebilirsin.
3. F5'e bas ve **Host • Kamp kur** düğmesine tıkla. Yeni kamp 17.51'de açılır. Başlangıçtaki küçük açıklığın ilerisinde ağaçların arasından güneşe bak.
4. Windows için Koz6-Atlas.exe dosyasını çalıştır. Oyun verileri dosyaya gömülüdür.

## Inspector üzerinden ışığı düzenle

1. **scenes/main.tscn** sahnesini aç. **Main → World → Forest → Sky** düğümü bir WorldEnvironment'tır. Yanındaki **Sun** bir DirectionalLight3D'dir. Sky üzerinde scripts/world_visuals.gd zaten bağlı. İkinci bir WorldEnvironment ekleme.
2. Sky seçiliyken Inspector'da aşağıdaki alanları değiştir. Değişiklikleri kaydet, oyunu yeniden çalıştır. Kod _ready sırasında Environment kaynağını oluşturur. **Scene → Remote** altında çalışan Sky düğümünü seçip Environment alanını genişleterek gerçek değerleri inceleyebilirsin.

| Sky alanı | Başlangıç değeri | Görüntüdeki etkisi |
|---|---:|---|
| Exposure | 1.04 | ACES ton eşlemesinden önceki pozlama |
| Contrast | 1.06 | Gündüz kontrastı. Geceleri 1.0'a yaklaşır |
| Saturation | 1.09 | Gündüz renk doygunluğu. Geceleri 0.99'a yaklaşır |
| Occlusion | 1.55 | Forward+ ekran alanı ortam gölgeleme şiddeti |
| Shadow Distance | 76 m | Güneş gölgelerinin son mesafesi |
| Fog Start | 22 m | Açık havada derinlik sisinin başladığı mesafe |

3. **Remote → Sun** altında Shadow etkin, dört kademeli paralel gölge ve kademe geçişleri açık olmalı. Bias 0.035 ve Normal Bias 0.76. Güneş başlangıçta ufuktan yaklaşık 19.7° yüksekte. Yönü ve rengi saatle otomatik güncellenir. Inspector'dan sabit bir dönüş verirsen saati güncelleyen apply fonksiyonu bunu değiştirir.
4. Sky içinde **Tonemap → ACES**, White 6.0, **SSAO** yarıçapı 1.12, Power 1.38, Detail 0.45, **Glow** 0.62. Açık havada sis 22–137 m aralığında derinlikle artar. Yağmurda 11–101 m aralığına iner. Gökyüzü, güneş diski, ay ve yıldızlar shaders/ember_sky.gdshader ile hesaplanır.
5. **Project Settings → Rendering** altında Directional Shadow Size 4096, MSAA 3D 2× ve SSAO Half Size açıktır. Daha düşük GPU yükü için önce gölge boyutunu 2048'e, Sky üzerindeki Shadow Distance değerini 48'e indir. Gerekirse MSAA 3D'yi kapat. Kod SSAO ve Glow'u yalnızca Forward+ modunda etkinleştirir.
6. Gündüz zamanını değiştirmek için scripts/world_visuals.gd içinde START ve DUSK sabitlerine bak. Oyun saati 06.00'dan itibaren dakika sayısını 1440'a böler. START = 711/1440, DUSK = 855/1440. Akşam çarpanı network/network_manager.gd içinde 0.55. Bu nedenle ilk gece yaklaşık 109 gerçek saniye sonra, saat 20.15'te başlar. Uyku hariç tam döngü yaklaşık 649 saniyedir.

## Malzemeleri değiştir

1. **Remote → Main → World → Forest → Terrain → Ground → Meadow → Material Override** yolunda StandardMaterial3D bulunur. make_ground() zemin rengini, kabartmayı ve pürüzlülüğü FastNoiseLite ile oluşturur. NoiseTexture2D boyutu 512 × 512, mipmap ve kesintisiz döşeme açık. Roughness 0.96, Normal Scale 0.46. UV1 ölçeği 28, UV2 ölçeği 107. Detay katmanı için PlaneMesh üzerinde Add UV2 açık olmalı.
2. **scenes/world/forest_generator.gd** içinde generate() fonksiyonundaki üç çam rengini düzenleyebilirsin. Boy çarpanı 0.75–1.40, dönüş 0–360°. Haritanın ortak tohumundan ayrı bir görsel sayı dizisi türetilir. Böylece renk ve açı seçimleri kaynakların yerlerini değiştirmez. Taçlar ve otlar 32 metrelik hücrelere ayrılmış MultiMesh örnekleridir.
3. **Remote → Main → Players → 1 → Head → CameraPivot → Camera3D → HandPivot → ToolHolder → Axe** yolunda baltanın yüzeylerini inceleyebilirsin. Sap, deri ve metal yüzeyler art/field.glb içinde. Ahşap damarları ve çelik çizikleri renk ve normal haritalarıyla çizilir.
4. Ağaçların dal dokusu için art/field_needle_spray.png kullanılır. Uzakta yaprakların kaybolmasını azaltmak için içe aktarılan dokunun mipmap alfa kapsamı korunur. Çim kümeleri 60 m ve ağaçlar 136 m görünürlük sınırına sahiptir.
5. Zanaat önizlemeleri ui/item_view.gd içinde 384 × 384 boyutlu ayrı bir sahnede çizilir. Sadece model seçimi ve döndürme işlemleri yeni bir kare ister.


## HUD ve hızlı erişim

- ui/ui.gd içindeki setup_hud() düğümleri oluşturur. refresh() gün, saat, oyuncu sayısı, çanta miktarları ve göstergeleri mevcut oyun verisinden okur. ui/hud_icon.gd durum ikonlarını çizer. Diğer simgeler zanaat ekranındaki Art sınıfını paylaşır.
- **1** meyve, **2** pişmiş et, **3** su kullanır. İlgili değer zaten doluysa veya eşya yoksa stok eksilmez. **4** baltayı kuşanır veya kaldırır. **5** ve **C** ateş önizlemesini açar. Üç odun ve iki taş ile uygun bir yerde sol tıklayarak kur. Sağ tık iptal eder.
- **Esc** ile imleci serbest bırakıp yuvalara tıklayabilirsin. İnşa sırasında ilk Esc önizlemeyi kapatır. **H** kontrol panelini açar veya kapatır. **Tab**, **I** veya **Z** doğrudan zanaat ekranını açar. **F8** test korumasını değiştirir.
- Input Map eylemleri project.godot içinde tanımlı. Yeni eylemler quick_slot_4, quick_slot_5 ve controls_help. Kısayolu değiştirirsen setup_hud() içindeki tuş etiketini de güncelle.

## Kodları başka bir sahneye taşı

Bağımsız ışık ve zemini kullanmak için scripts/world_visuals.gd ile shaders/ember_sky.gdshader dosyalarını aynı göreli konumlara kopyala. Bir Node3D altında Sky adlı WorldEnvironment ve Sun adlı DirectionalLight3D oluştur. Sky'a world_visuals.gd bağla. Aynı üst düğüme Ground adlı MeshInstance3D ekle ve üst düğümün betiğine aşağıdakini yerleştir. Bu örnekte saat sabittir.

~~~gdscript
extends Node3D

func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(200, 200)
	plane.add_uv2 = true
	$Ground.mesh = plane
	$Ground.material_override = $Sky.soil
	$Sky.apply(711.0 / 1440.0)
~~~

Yürünebilir zemin için ayrıca StaticBody3D altında BoxShape3D kullanan bir CollisionShape3D ekle. Boyutu (200, 1, 200), yerel Y konumu -0.5 olsun. KÖZ projesi bunu otomatik kurar. HUD ve balta KÖZ oyuncu, ağ ve envanter düğümlerine bağlıdır. Tam çalışan örnek için kaynak arşivindeki ana sahneyi kullan.

## Doğrulama

Godot 4.8 Forward+ üzerinde gün batımı ve gece görüntüleri alındı. Kaynak arşivinde tests/hud_test.gd ve diğer dört test bulunur. Dört oyunculu RPC testi aynı süreçte bellek üzerinden çalışır. Bu ortamda ayrı işlemler arasındaki UDP denemesi zaman aşımına uğradı. İki bilgisayarda LAN bağlantısı doğrulanmadı. Windows test ortamında Godot, sistem kök sertifika deposunu okuyamadığını da bildirdi. Yerel görüntüleme ve oyun testleri çalıştı.

