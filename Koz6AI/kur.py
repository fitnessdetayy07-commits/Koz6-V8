"""One-time installation outside the Godot asset tree."""
import os, subprocess, sys, shutil, venv
from pathlib import Path
HERE = Path(__file__).resolve().parent
ROOT = Path(os.environ.get("LOCALAPPDATA") or Path.home()/".local/share")/"Koz6AI"
PYTHON = ROOT/"runtime"/("Scripts/python.exe" if os.name == "nt" else "bin/python")

def run(*args):
    subprocess.run([str(PYTHON), *map(str, args)], check=True)

if __name__ == "__main__":
    if sys.version_info[:2] not in [(3, 11), (3, 12)]:
        sys.exit("Python 3.11 veya 3.12 gerekli.")
    print("KÖZ / Taklitçi   •   Yerel konuşma motoru")
    print("Kurulum klasörü", ROOT)
    print("İlk kurulum birkaç GB veri indirir. Konuşmalar bilgisayarında işlenir.")
    print("1   Türkçe yazılı ve sesli soru, yazılı yanıt")
    print("2   Bunlara ek olarak kendi sesinle yanıt (XTTS-v2)")
    mode = input("Seçim [1/2, diğer tuşlar iptal]  ").strip()
    if mode not in ("1", "2"): sys.exit(0)
    if mode == "2":
        print("XTTS-v2 ve ürettiği sesler yalnız ticari olmayan kullanım içindir.")
        print("https://huggingface.co/coqui/XTTS-v2/blob/main/LICENSE.txt")
        if input("Lisansı okuyup kabul ediyorsan KABUL yaz  ").strip() != "KABUL":
            sys.exit("Kurulum iptal edildi.")
    cuda = input("NVIDIA CUDA 12.6 uyumlu sürücün varsa GPU yaz. Enter ile CPU  ").strip().upper()=="GPU"
    ROOT.mkdir(parents=True, exist_ok=True)
    marker=ROOT/"ready"
    marker.unlink(missing_ok=True)
    venv.create(ROOT/"runtime", with_pip=True)
    run("-m","pip","install","--upgrade","pip")
    run("-m","pip","install","torch==2.8.0","torchaudio==2.8.0","--index-url",
        "https://download.pytorch.org/whl/"+("cu126" if cuda else "cpu"))
    packages=["transformers==4.57.6","huggingface-hub>=0.34,<1","safetensors>=0.5.3",
        "faster-whisper==1.2.1","numpy>=1.26,<2.3","soundfile>=0.12","scipy>=1.13","six>=1.16"]
    if mode=="2": packages.append("coqui-tts==0.27.5")
    run("-m","pip","install",*packages)
    shutil.copyfile(HERE/"worker.py", ROOT/"worker.py")
    run(ROOT/"worker.py","install",mode)
    run(ROOT/"worker.py","verify",mode)
    marker.write_text(mode,encoding="ascii")
    print("Hazır. KÖZ içinde F10, ardından F1 ile dene.")
