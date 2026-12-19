"""Comparison sheet: each variant big, and mocked as the 31-px minimap button (17-px icon) at 1x and 4x."""
import sys
from PIL import Image, ImageDraw
ICON_PX = int(sys.argv[2]); names = sys.argv[3:]
out = sys.argv[1]

def button(icon, s=17):
    # Rough stand-in for the minimap button: dark disc, 17 px icon, gold ring.
    b = Image.new("RGBA", (31, 31), (0, 0, 0, 0))
    d = ImageDraw.Draw(b)
    d.ellipse((3, 2, 28, 28), fill=(15, 12, 10, 255))
    o = (31 - s) // 2; ic = icon.resize((s, s), Image.LANCZOS)
    m = Image.new("L", (s, s), 0); ImageDraw.Draw(m).ellipse((0, 0, s - 1, s - 1), fill=255)
    b.paste(ic, (o, o - 1), m)
    d.ellipse((4, 3, 28, 27), outline=(200, 160, 70, 255), width=2)
    return b

pad, big = 20, 192
W = pad + len(names) * (big + pad)
H = pad + big + pad + 124 + pad + 20
sheet = Image.new("RGBA", (W, H), (58, 62, 54, 255))  # greenish, like a minimap
d = ImageDraw.Draw(sheet)
for i, (label, path) in enumerate(n.split("=") for n in names):
    icon = Image.open(path).convert("RGBA")
    x = pad + i * (big + pad)
    d.text((x, 4), label, fill=(240, 240, 240, 255))
    sheet.paste(icon.resize((big, big), Image.NEAREST), (x, pad))
    btn = button(icon, ICON_PX)
    y = pad + big + pad
    sheet.paste(btn, (x, y + 40), btn)                      # actual size
    b4 = btn.resize((124, 124), Image.NEAREST)
    sheet.paste(b4, (x + 50, y), b4)                        # 4x zoom
    d.text((x, y + 75), "actual", fill=(220, 220, 220, 255))
    d.text((x + 70, y + 126), "4x zoom", fill=(220, 220, 220, 255))
sheet.save(out)
