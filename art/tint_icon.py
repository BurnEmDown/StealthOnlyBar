"""Violet-tints the Stealth icon and adds a small row of action-bar slots along the bottom.

usage: tint_icon.py <input image> <out.png> <out.tga> <preview.png>
Works at 256 px for clean shapes, outputs 64x64 (what the game uses).
"""
import sys
import cairocffi as cairo
from PIL import Image, ImageOps, ImageDraw

src, out_png, out_tga, out_preview = sys.argv[1:5]
# optional: slot size, gap, slot count, top y (256-px scale; "bottom" = along the bottom edge)
SLOT = int(sys.argv[5]) if len(sys.argv) > 5 else 46
GAP = int(sys.argv[6]) if len(sys.argv) > 6 else 10
COUNT = int(sys.argv[7]) if len(sys.argv) > 7 else 3
TOP = sys.argv[8] if len(sys.argv) > 8 else "bottom"
S = 256

orig = Image.open(src).convert("RGB")
big = orig.resize((S, S), Image.LANCZOS)

# Violet tint: map brightness onto a dark-indigo -> violet -> lavender ramp,
# then blend with the original so some of its detail and warmth stays.
gray = ImageOps.grayscale(big)
gray = ImageOps.autocontrast(gray, cutoff=1)
violet = ImageOps.colorize(gray, black=(10, 4, 22), mid=(120, 70, 200), white=(236, 220, 255), midpoint=110)
tinted = Image.blend(big, violet, 0.78).convert("RGBA")

# Action-bar mark: a dark strip with three small slots along the bottom edge.
surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, S, S)
ctx = cairo.Context(surf)


def rounded(x, y, w, h, r):
    ctx.new_sub_path()
    ctx.arc(x + w - r, y + r, r, -1.5708, 0)
    ctx.arc(x + w - r, y + h - r, r, 0, 1.5708)
    ctx.arc(x + r, y + h - r, r, 1.5708, 3.1416)
    ctx.arc(x + r, y + r, r, 3.1416, 4.7124)
    ctx.close_path()


slot, gap, n = SLOT, GAP, COUNT
row_w = n * slot + (n - 1) * gap
x0 = (S - row_w) / 2
y0 = S - slot - 16 if TOP == "bottom" else int(TOP)

# Backing strip so the slots read against the busy art.
rounded(x0 - 9, y0 - 9, row_w + 18, slot + 18, 12)
ctx.set_source_rgba(0.03, 0.01, 0.07, 0.82)
ctx.fill()

for i in range(n):
    x = x0 + i * (slot + gap)
    rounded(x, y0, slot, slot, 7)
    grad = cairo.LinearGradient(0, y0, 0, y0 + slot)
    lit = (i == n // 2)  # middle slot "pressed"/highlighted
    if lit:
        grad.add_color_stop_rgb(0, 0.80, 0.62, 1.00)
        grad.add_color_stop_rgb(1, 0.45, 0.25, 0.80)
    else:
        grad.add_color_stop_rgb(0, 0.30, 0.20, 0.48)
        grad.add_color_stop_rgb(1, 0.14, 0.08, 0.26)
    ctx.set_source(grad)
    ctx.fill_preserve()
    ctx.set_line_width(max(5, slot // 9))
    ctx.set_source_rgba(0.93, 0.86, 1.0, 0.95 if lit else 0.75)
    ctx.stroke()

surf.flush()
mark = Image.frombuffer("RGBA", (S, S), bytes(surf.get_data()), "raw", "BGRA", 0, 1).copy()
final_big = Image.alpha_composite(tinted, mark)

icon = final_big.resize((64, 64), Image.LANCZOS)
icon.save(out_png)
icon.save(out_tga, compression=None)

# Preview: original | new (both at 4x), and a round minimap-size crop at 2x.
pad = 20
orig4 = orig.resize((224, 224), Image.NEAREST).convert("RGBA")
new4 = icon.resize((256, 256), Image.NEAREST)
mm = icon.resize((44, 44), Image.LANCZOS)
mask = Image.new("L", (44, 44), 0)
ImageDraw.Draw(mask).ellipse((0, 0, 43, 43), fill=255)
round2 = Image.new("RGBA", (44, 44), (0, 0, 0, 0))
round2.paste(mm, (0, 0), mask)
round2 = round2.resize((88, 88), Image.NEAREST)

W = pad + 224 + pad + 256 + pad + 88 + pad
prev = Image.new("RGBA", (W, 256 + pad * 2 + 22), (40, 40, 40, 255))
d = ImageDraw.Draw(prev)
prev.paste(orig4, (pad, pad + 16))
prev.paste(new4, (pad * 2 + 224, pad))
prev.paste(round2, (pad * 3 + 224 + 256, pad), round2)
d.text((pad, pad + 244), "original", fill=(200, 200, 200, 255))
d.text((pad * 2 + 224, pad + 262), "new (64 px)", fill=(200, 200, 200, 255))
d.text((pad * 3 + 224 + 256, pad + 96), "minimap", fill=(200, 200, 200, 255))
prev.save(out_preview)
print("ok")
