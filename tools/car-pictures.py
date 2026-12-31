# Turns the GTA 5 dealer-site photos (exported from the player's own GTA 5 with
# gta5-cars\tools\extract) into the app's car pictures.
#   py car-pictures.py <folder with exported .dds, searched deep> <out folder> [sheet.png]
# Each car gets <model>.png, 256x128, the size the phone draws them at.
import sys, pathlib
from PIL import Image

# model -> texture name on the GTA 5 sites, where it differs
SITE = {"feltzer2": "feltzer", "stingergt": "stingerg", "nightshade": "niteshad",
        "nero": "nero2", "specter": "specter2", "italigtb": "italigtb2"}
CARS = ("zentorno adder t20 turismor osiris entityxf krieger nero prototipo fmj vacca bullet jester4 "
        "kanjo jester3 sentinel3 zion3 glendale massacro dukes ninef reaper nightshade tampa "
        "openwheel1 lm87 italigto pariah ztype stingergt infernus cheetah tyrant entity2 vagner visione "
        "deveste autarch xa21 sc1 penetrator kuruma comet2 feltzer2 elegy2 specter pfister811 italigtb "
        "seven70 gp1 torero taipan tigon ignus zeno s80 schlagen zr350 rt3000 corsita sm722 euros calico "
        "locust vigilante").split()

src, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)
found = {}
for p in src.rglob("*.dds"):
    found.setdefault(p.stem.lower(), []).append(p)

def newest(name):
    paths = sorted(found.get(name, []), key=lambda p: str(p))
    return paths[-1] if paths else None

missing, done = [], []
for car in CARS:
    name = SITE.get(car, car)
    small, big = newest(name), newest(name + "_b")
    if small is None:
        missing.append(car); continue
    # list rows: the site's listing photo, 128x64
    Image.open(small).convert("RGB").resize((128, 64), Image.LANCZOS).save(out / f"{car}_s.png", optimize=True)
    # the car's page: the hero photo, the top panel of the site's big 512x512 picture
    img = Image.open(big).convert("RGB") if big is not None else None
    if img is not None and img.size == (512, 512):
        img = img.crop((0, 8, 512, 264))
    else:
        img = Image.open(small).convert("RGB")
    img.resize((384, 192), Image.LANCZOS).save(out / f"{car}.png", optimize=True)
    done.append(car)

print(f"pictures {len(done)} of {len(CARS)}; missing: {' '.join(missing) or 'none'}")
if len(sys.argv) > 3:
    cols = 6
    rows = (len(done) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * 128, rows * 64), (20, 20, 20))
    for i, car in enumerate(done):
        sheet.paste(Image.open(out / f"{car}.png").resize((128, 64)), ((i % cols) * 128, (i // cols) * 64))
    sheet.save(sys.argv[3])
sys.exit(1 if missing else 0)
