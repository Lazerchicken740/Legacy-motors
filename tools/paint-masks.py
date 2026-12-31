# Makes each car photo's paint layer, so the phone can show the car in the colour picked.
#   py paint-masks.py <pictures folder (from car-pictures.py)> [check sheet.png]
# For <model>.png writes <model>_paint.png: white-to-grey shading where the body paint is,
# transparent elsewhere. The app draws the photo, then this layer tinted with the paint's colour.
import sys, pathlib
import numpy as np, cv2
from PIL import Image

folder = pathlib.Path(sys.argv[1])
cars = sorted(p.stem for p in folder.glob("*.png") if not p.stem.endswith(("_s", "_paint", "_gloss")))

def car_region(bgr):
    h, w = bgr.shape[:2]
    mask = np.zeros((h, w), np.uint8)
    rect = (int(w * 0.02), int(h * 0.06), int(w * 0.96), int(h * 0.92))
    bg, fg = np.zeros((1, 65), np.float64), np.zeros((1, 65), np.float64)
    cv2.grabCut(bgr, mask, rect, bg, fg, 6, cv2.GC_INIT_WITH_RECT)
    return np.where((mask == cv2.GC_FGD) | (mask == cv2.GC_PR_FGD), 1, 0).astype(np.uint8)

def biggest(mask, keep=3):
    n, lab, stats, _ = cv2.connectedComponentsWithStats(mask, 8)
    if n <= 1:
        return mask
    order = np.argsort(-stats[1:, cv2.CC_STAT_AREA])[:keep] + 1
    least = stats[order[0], cv2.CC_STAT_AREA] * 0.08
    out = np.zeros_like(mask)
    for i in order:
        if stats[i, cv2.CC_STAT_AREA] >= least:
            out[lab == i] = 1
    return out

FORCE_COLOUR = {"nero", "baller", "trophytruck", "yosemite3", "mesa3"}  # dark or on a busy backdrop: go by hue
FORCE_WHITE = {"windsor", "rebla"}  # a pale body under a tinted light: go by brightness
# wheels the circle search misses: x, y, radius in the 384x192 photo
WHEELS = {"everon": [(207, 150, 40), (71, 112, 26)], "sandking": [(223, 146, 35), (63, 124, 28), (325, 150, 20)]}
kinds = {}
for car in cars:
    rgb = np.array(Image.open(folder / f"{car}.png").convert("RGB"))
    bgr = cv2.cvtColor(rgb, cv2.COLOR_RGB2BGR)
    fg = car_region(bgr)
    hsv = cv2.cvtColor(bgr, cv2.COLOR_BGR2HSV).astype(np.float32)
    H, S, V = hsv[..., 0] * 2, hsv[..., 1] / 255, hsv[..., 2] / 255  # hue in degrees
    h_img, w_img = fg.shape
    # the wheels: circles in the lower part of the car, kept out of the paint
    grey_img = cv2.medianBlur(cv2.cvtColor(bgr, cv2.COLOR_BGR2GRAY), 5)
    circles = cv2.HoughCircles(grey_img, cv2.HOUGH_GRADIENT, dp=1.2, minDist=w_img * 0.18, param1=120, param2=28,
                               minRadius=int(h_img * 0.10), maxRadius=int(h_img * 0.26))
    wheels = np.zeros_like(fg)
    v_img = cv2.cvtColor(bgr, cv2.COLOR_BGR2HSV)[..., 2]
    if circles is not None:
        for x, y, r in circles[0][:8]:
            if y < h_img * 0.5:
                continue
            # a wheel has a black tyre round its rim: check the ring just inside the circle
            ring = np.zeros_like(fg)
            cv2.circle(ring, (int(x), int(y)), int(r), 1, -1)
            cv2.circle(ring, (int(x), int(y)), int(r * 0.82), 0, -1)
            on = ring == 1
            if on.sum() > 0 and (v_img[on] < 50).mean() > 0.45:
                cv2.circle(wheels, (int(x), int(y)), int(r * 0.88), 1, -1)
    for x, y, r in WHEELS.get(car, ()):
        cv2.circle(wheels, (x, y), r, 1, -1)
    inside = (fg == 1) & (wheels == 0)
    vivid = inside & (S > 0.2) & (V > 0.2)
    if car in FORCE_WHITE:
        paint = inside & (V > 0.30) & (S < 0.60)
        kind = "white"
    elif car in FORCE_COLOUR or vivid.sum() > inside.sum() * 0.12 and (np.median(V[vivid]) >= 0.35 or car in FORCE_COLOUR):  # dark greens/blues go by brightness
        hist, _ = np.histogram(H[vivid], bins=36, range=(0, 360))
        peak = (np.argmax(hist) + 0.5) * 10
        dh = np.abs((H - peak + 180) % 360 - 180)
        paint = inside & (dh < 30) & (S > 0.14) & (V > 0.10)
        kind = "colour"
    elif np.median(V[inside]) > 0.5:
        paint = inside & (V > 0.48) & (S < 0.28)
        kind = "white"
    else:
        paint = inside & (V > 0.07) & (V < 0.6)
        kind = "dark"
    paint = paint.astype(np.uint8)
    paint = cv2.morphologyEx(paint, cv2.MORPH_OPEN, np.ones((2, 2), np.uint8))
    paint = cv2.morphologyEx(paint, cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8))
    paint = biggest(paint & inside.astype(np.uint8))
    alpha = cv2.GaussianBlur(paint.astype(np.float32), (3, 3), 0)
    vals = V[paint == 1]
    ref = np.percentile(vals, 80) if vals.size > 50 else 1.0
    shade = np.clip(V / max(ref, 0.05), 0, 1) ** 1.6
    if kind == "dark":
        shade = 0.2 + 0.8 * shade  # a black body has little shading to lift
    grey = (shade * 255).astype(np.uint8)
    out = np.dstack([grey, grey, grey, (alpha * 255).astype(np.uint8)])
    Image.fromarray(out, "RGBA").save(folder / f"{car}_paint.png", optimize=True)
    # the gloss: the photo's own highlights on the paint, drawn white over the tinted paint
    top = np.percentile(vals, 97) if vals.size > 50 else 1.0
    gloss = np.clip((V - ref) / max(top - ref, 0.04), 0, 1) * alpha * 0.85
    white = np.full_like(grey, 255)
    Image.fromarray(np.dstack([white, white, white, (gloss * 255).astype(np.uint8)]), "RGBA").save(
        folder / f"{car}_gloss.png", optimize=True)
    kinds[car] = (kind, round(float(paint.mean()), 3))

print(" ".join(f"{c}:{k}:{a}" for c, (k, a) in kinds.items()))

if len(sys.argv) > 2:
    tints = [(200, 30, 30), (30, 80, 200), (240, 200, 40)]
    cols = 6
    tw, th = 192, 96
    rows = (len(cars) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * tw, rows * th), (20, 20, 20))
    for i, car in enumerate(cars):
        photo = Image.open(folder / f"{car}.png").convert("RGBA")
        layer = np.array(Image.open(folder / f"{car}_paint.png")).astype(np.float32) / 255
        t = np.array(tints[i % 3], np.float32) / 255
        tinted = np.dstack([layer[..., :3] * t, layer[..., 3:]])
        top = Image.fromarray((tinted * 255).astype(np.uint8), "RGBA")
        photo.alpha_composite(top)
        photo.alpha_composite(Image.open(folder / f"{car}_gloss.png").convert("RGBA"))
        sheet.paste(photo.convert("RGB").resize((tw, th)), ((i % cols) * tw, (i // cols) * th))
    sheet.save(sys.argv[2])
