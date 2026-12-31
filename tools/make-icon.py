# Legacy Motors: the phone tile's icon, 256x256: a gold-ringed dark tile with a car and "LM".
import sys
from PIL import Image, ImageDraw, ImageFont

S = 256
GOLD = (212, 175, 55, 255)
img = Image.new("RGBA", (S * 4, S * 4), (0, 0, 0, 0))  # drawn 4x and scaled down: smooth edges
d = ImageDraw.Draw(img)
k = 4
d.rounded_rectangle((0, 0, S * k - 1, S * k - 1), radius=56 * k, fill=(16, 16, 19, 255))
d.rounded_rectangle((10 * k, 10 * k, (S - 10) * k, (S - 10) * k), radius=48 * k, outline=GOLD, width=6 * k)

# the car, side on
cx, cy, w = 128 * k, 150 * k, 176 * k
h = int(w * 0.36)
x0 = cx - w // 2
y0 = cy - h // 2
d.rounded_rectangle((x0 + int(w * 0.24), y0 + int(h * 0.10), x0 + int(w * 0.70), y0 + int(h * 0.52)), radius=int(h * 0.22), fill=GOLD)
d.rounded_rectangle((x0 + int(w * 0.29), y0 + int(h * 0.17), x0 + int(w * 0.46), y0 + int(h * 0.44)), radius=int(h * 0.06), fill=(16, 16, 19, 255))
d.rounded_rectangle((x0 + int(w * 0.48), y0 + int(h * 0.17), x0 + int(w * 0.65), y0 + int(h * 0.44)), radius=int(h * 0.06), fill=(16, 16, 19, 255))
d.rounded_rectangle((x0, y0 + int(h * 0.40), x0 + w, y0 + int(h * 0.78)), radius=int(h * 0.16), fill=GOLD)
for at in (0.21, 0.79):
    wx, wy, r = x0 + int(w * at), y0 + int(h * 0.80), int(h * 0.21)
    d.ellipse((wx - r, wy - r, wx + r, wy + r), fill=(16, 16, 19, 255))
    r2 = int(h * 0.09)
    d.ellipse((wx - r2, wy - r2, wx + r2, wy + r2), fill=(140, 140, 146, 255))

font = ImageFont.truetype("arialbd.ttf", 74 * k)
t = "LM"
box = d.textbbox((0, 0), t, font=font)
d.text(((S * k - (box[2] - box[0])) // 2 - box[0], 34 * k - box[1]), t, font=font, fill=(245, 245, 245, 255))

img.resize((S, S), Image.LANCZOS).save(sys.argv[1])
print("icon:", sys.argv[1])
