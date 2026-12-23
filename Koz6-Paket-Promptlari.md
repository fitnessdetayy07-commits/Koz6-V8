# KÖZ 6 • Altı geliştirme paketi

Her istekte güncel proje arşivini ekle. Ortak talimatı ve seçtiğin paketi birlikte kullan. Daha önce eklenmiş özellikleri koru ve eksikleri tamamla.

## Ortak talimat

Godot 4.x ve GDScript uzmanı olarak KÖZ 6'nın en güncel kaynağında çalış. Önce mevcut sahneleri, ağ otoritesini, kayıt şemasını ve tests klasörünü incele. Crafting, hayatta kalma, inşa, Taklitçi ve test korumasını koru. Dünyayı aynı tohumla bütün oyuncularda tutarlı üret. Paylaşılan etkileşimleri sunucuda doğrula. Geç bağlanan oyuncuları, eski kayıtları ve performansı gözet. Türkçe arayüz ve mevcut tuş atamalarını koru. Değişiklikleri uygula. Otomatik testleri ve iki pencereli Host/Join denemesini çalıştır. Windows x64 EXE, kaynak ZIP, oyun içi görüntü, kısa kontrol listesi ve doğrulayamadığın noktaları ver.

## 1 • Açık dünya

Haritayı 2 × 2 km yap. Yakın çevreyi asenkron parçalar halinde yükle. Ormanı, tepeleri, patikaları ve kayalıkları tohuma göre çeşitlendir. Hasarlı araç, kırık cam, arızalı far, duman ve kıvılcım içeren kaza alanı oluştur. Girilebilir ormancı kulübesine açılabilen kapı ve çekmeceler, yatak, soba, masa, dolap, eski fotoğraf ve belgeler ekle. Bölgesel ganimet tabloları ve oyuncuya özel keşif haritası kullan. PBR, rüzgâr, MultiMesh, LOD, HLOD ve örtülme elemesini uygula. Farklı köşelerde oynama, yeniden yükleme ve kesilen ağacın geri gelmemesini test et.

## 2 • Taklitçi davranışı

Taklitçinin izleme, saklanma, kandırma, avlanma ve geri çekilme durumlarını geliştir. Görüş hattı, patika, ağaç, ateş, grup mesafesi ve düdük ritmini hesaba kat. Oyuncunun görebileceği yerde aniden belirmesini önle. Kamp çevresinde izler, sahte yemler ve yönlü sesler kullan. Tek oyunculu modda da karşılaşma sağla. F7 denemesini ve F8 korumasını koru. Kapalı kapı arkasına hasar verilmediğini ve her istemcinin aynı hedefi gördüğünü doğrula.

## 3 • Ses ve kopyalama

Mevcut F2 izinli F6 çağrılarını incele. Bas-konuş, mesafeye bağlı üç boyutlu ses, sessize alma ve ses düzeyi ekle. Taklitçinin konuşmayı tekrar oynatması için ayrı, varsayılan olarak kapalı izin iste. Sadece bu oturumda paylaşılan en fazla iki saniyelik çağrıyı bellekte tut. Diske yazma. İzin iptalinde ve çıkışta sil. Kopya görünümünde kıyafet, ekipman ve yürüyüşü eşleştir. Oyuncunun anlayabileceği küçük görsel ipuçları bırak. Mikrofonsuz, bağlantı kesintili ve izin iptalli senaryoları test et.

## 4 • Maden, şelale ve köy

Tohuma bağlı çökmüş maden, şelale arkasında gizli mağara ve terk edilmiş köy oluştur. Kırık köprü onarımı, alternatif giriş, su sesi, damlalar, nemli kaya, girilebilir evler ve bölgesel kaynaklar ekle. Keşifleri haritaya işle. Yol bulma, mağara aydınlatması ve çarpışmayı sınayarak hiçbir girişin kapanmadığını doğrula. Aynı sandık iki oyuncuya iki kez ödül vermesin.

## 5 • Zirve ve tahliye

Radyo kulesi, karlı dağ, yeraltı tesisi ve helikopter alanını birbirine bağla. Kule elektriğini onarma, soğuktan korunma, tesiste yedek parça arama ve tahliye sinyali gönderme hedefleri ekle. Zorunlu ana hikâye yerine isteğe bağlı keşif kullan. Tahliye grubun onayını gerektirsin. Geç katılım, yarıda kaydetme ve yeniden başlatma sırasında hedeflerin kaybolmadığını test et.

## 6 • Atmosfer ve optimizasyon

Gece olaylarını oyuncu konumu, hava, grup büyüklüğü ve son gerilim anına göre yöneten bir sistem oluştur. Kapıya vurma, ormanın sessizleşmesi, uzakta beliren silüet ve sahte düdük gibi olayları seyrek kullan. Animasyon geçişlerini, ayak temasını, silah tutuşunu ve mekânsal sesi iyileştir. Aynı tohum ve kamera rotasında önce ve sonra kare sürelerini, yüzde birlik düşük FPS değerlerini, bellek ve çizim çağrılarını ölç. Düşük, orta ve yüksek profilleri dene. Ölçmediğin sonuçları tahmin olarak bile sunma.
