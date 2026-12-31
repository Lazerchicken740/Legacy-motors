# Car pictures for the cars added in 1.10.0, in car-pictures.py's sizes: <car>.png 384x192, <car>_s.png 128x64.
#   py car-pictures-2.py <folder with exported .dds> <folder with the packs' screenshots> <out folder>
# Most come from GTA 5's dealer sites. Those a site shows only customized, or not at all, come from
# screenshots of the packs' own cars in GTA 6 ("<name> - front.jpg").
import sys, pathlib
from PIL import Image

SITE = {"rancherxl": "rancherx", "cavalcade": "cavcade", "stalion": "stallion", "btype": "roosevelt"}
SHOTS = {"trophytruck": "Trophy Truck", "voodoo": "Voodoo", "windsor": "Windsor", "sabregt": "Sabre Turbo",
         "yosemite3": "Yosemite Rancher", "baller": "Baller"}
CARS = ("turismo2 champion coquette6 coquette3 monroe stinger casco sandking caracara2 everon bodhi2 mesa3 kalahari "
        "brawler rancherxl cavalcade novak rebla sadler stalion btype").split()
BOX = (230, 295, 1470, 915)  # where the car stands in the 1792x1008 screenshots

src, shots, out = map(pathlib.Path, sys.argv[1:4])
out.mkdir(parents=True, exist_ok=True)
found = {}
for p in sorted(src.rglob("*.dds"), key=str):
    found[p.stem.lower()] = p

def save(img, small, car):
    img.resize((384, 192), Image.LANCZOS).save(out / f"{car}.png", optimize=True)
    small.resize((128, 64), Image.LANCZOS).save(out / f"{car}_s.png", optimize=True)

for car in CARS:
    name = SITE.get(car, car)
    big = Image.open(found[name + "_b"]).convert("RGB")
    assert big.size == (512, 512), f"{car}: {big.size}"
    save(big.crop((0, 8, 512, 264)), Image.open(found[name]).convert("RGB"), car)
for car, name in SHOTS.items():
    img = Image.open(shots / f"{name} - front.jpg").convert("RGB")
    assert img.size == (1792, 1008), f"{car}: {img.size}"
    img = img.crop(BOX)
    save(img, img, car)
print("pictures", len(CARS) + len(SHOTS))