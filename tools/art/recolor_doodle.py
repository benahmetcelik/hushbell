"""Recolour an Open Doodles PNG (CC0) into the app theme: line, fill and accent colours.
Usage: python3 recolor_doodle.py <src.png> <out.png> <line #hex> <fill #hex> <accent #hex> [width]
Pixels are classified by luminance/saturation of the source (black line, white fill, pink accent) and keep their alpha."""
import sys
from PIL import Image

def hx(s):
    s = s.lstrip('#'); return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))

src, out, line, fill, acc = sys.argv[1:6]
w = int(sys.argv[6]) if len(sys.argv) > 6 else 768
im = Image.open(src).convert('RGBA')
im = im.resize((w, im.height * w // im.width), Image.LANCZOS)
L, F, A = hx(line), hx(fill), hx(acc)
px = im.load()
for y in range(im.height):
    for x in range(im.width):
        r, g, b, a = px[x, y]
        if a == 0: continue
        sat = max(r, g, b) - min(r, g, b)
        if sat > 60:
            c = A
        else:
            t = (r + g + b) / 765.0  # 0 = line, 1 = fill; blend keeps antialiasing
            c = tuple(round(L[i] * (1 - t) + F[i] * t) for i in range(3))
        px[x, y] = (*c, a)
im = im.crop(im.getchannel("A").getbbox())
im.save(out, optimize=True)
