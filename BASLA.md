# Koz6 V8 • Godot 4.8 Forward+

Koz6-Sinirsiz-Test sürümünden oluşturuldu. Arşivi ayrı bir klasöre çıkarın. Godot proje yöneticisinde project.godot dosyasını içe aktarın. İlk doku işlemi bittikten sonra F5 ile çalıştırın. Python kurulumu gerekmez. Önceki sürümün kayıt yolunu kullanır.

## Görsellik

Duvar, kırık duvar, kapı kasası, pencere, sürgülü kanat, sandık ve soba için 7 yakın ve 7 uzak model bulunur. Duvar ve kanat geçişi 24 m, sandık ve soba geçişi 14 m'dir. Modüllerin 4 × 2,68 m ölçeğini Godot uygular. 2K yüzeyler scripts/koz6_assets.gd ile bağlanır. Tek başına GLB açarsanız düşük çözünürlüklü yedek malzemeleri görürsünüz.

build_k8.py Blender 4.5'te geometri ve LOD dosyalarını tekrar üretir. Hazır projede çalıştırılması gerekmez. Dokular art/k8 dizinindedir. Gölgeler, ortam ışığı ve ekran ayarları oyunda görünümü değiştirir.

## Doku kaynakları

Poly Haven, CC0 • https://polyhaven.com/license

- https://polyhaven.com/a/rough_wood
- https://polyhaven.com/a/rust_coarse_01
- https://polyhaven.com/a/rusty_metal_04

Her set renk, OpenGL normal ve pürüzlülük haritaları içerir. Malzemeler shaders/k8_surface.gdshader ile tonlanır.

