"""Crop the gold trap glyph out of trap_starcard.png (no card border)."""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
src = ROOT / "app/assets/art/star_cards/trap_starcard.png"
out = ROOT / "app/assets/art/star_cards/trap_icon.png"


def sat(r: int, g: int, b: int) -> float:
    mx, mn = max(r, g, b), min(r, g, b)
    return (mx - mn) / mx if mx else 0.0


im = Image.open(src).convert("RGBA")
w, h = im.size
px = im.load()
margin = 14
xs: list[int] = []
ys: list[int] = []
for y in range(margin, h - margin):
    for x in range(margin, w - margin):
        r, g, b, a = px[x, y]
        if a < 200:
            continue
        if sat(r, g, b) > 0.35 and r > 140 and g > 90:
            xs.append(x)
            ys.append(y)

pad = 4
left = max(0, min(xs) - pad)
top = max(0, min(ys) - pad)
right = min(w, max(xs) + 1 + pad)
bot = min(h, max(ys) + 1 + pad)
crop = im.crop((left, top, right, bot))
cp = crop.load()
cw, ch = crop.size
for y in range(ch):
    for x in range(cw):
        r, g, b, a = cp[x, y]
        if sat(r, g, b) < 0.12 and min(r, g, b) > 200:
            cp[x, y] = (0, 0, 0, 0)

crop.save(out)
print(f"saved {out.relative_to(ROOT)} {crop.size}")
