# -*- coding: utf-8 -*-
"""يولّد أيقونات التطبيق من نفس ألوان الموقع (قلب وردي على خلفية غامقة)."""
from PIL import Image, ImageDraw, ImageFilter

BG = (13, 10, 16)          # --bg #0d0a10
GLOW = (42, 15, 44)        # #2a0f2c
PINK = (255, 61, 127)      # --pk #ff3d7f
PINK2 = (255, 122, 168)    # --pk2 #ff7aa8
GOLD = (255, 200, 87)      # --gold #ffc857


def heart_mask(size, scale=1.0):
    """قناع القلب بحجم size، مملوء بمقاس scale من الإطار."""
    S = size * 4
    m = Image.new('L', (S, S), 0)
    d = ImageDraw.Draw(m)
    s = S * scale
    cx, cy = S / 2, S / 2
    r = s / 4
    top = cy - s * 0.12
    d.ellipse([cx - s / 2, top - r, cx + s * 0.04, top + r], fill=255)
    d.ellipse([cx - s * 0.04, top - r, cx + s / 2, top + r], fill=255)
    d.polygon([(cx - s / 2, top), (cx + s / 2, top), (cx, cy + s * 0.52)], fill=255)
    return m.resize((size, size), Image.LANCZOS)


def heart_fill(size):
    """تدرّج وردي ← ذهبي جوه شكل القلب."""
    g = Image.new('RGB', (size, size))
    px = g.load()
    for y in range(size):
        for x in range(size):
            t = (x * 0.35 + (size - y) * 0.65) / size
            t = max(0.0, min(1.0, t))
            if t < 0.62:
                k = t / 0.62
                c = tuple(int(PINK[i] + (PINK2[i] - PINK[i]) * k) for i in range(3))
            else:
                k = (t - 0.62) / 0.38
                c = tuple(int(PINK2[i] + (GOLD[i] - PINK2[i]) * k) for i in range(3))
            px[x, y] = c
    return g


def background(size):
    """خلفية غامقة فيها وهج بنفسجي من فوق."""
    img = Image.new('RGB', (size, size), BG)
    glow = Image.new('RGB', (size, size), BG)
    d = ImageDraw.Draw(glow)
    d.ellipse([-size * 0.35, -size * 0.85, size * 1.35, size * 0.75], fill=GLOW)
    glow = glow.filter(ImageFilter.GaussianBlur(size * 0.08))
    return Image.blend(img, glow, 0.85)


def make(size, path, scale=0.86):
    base = background(size).convert('RGBA')
    m = heart_mask(size, scale)
    f = heart_fill(size).convert('RGBA')
    # ظل خفيف تحت القلب
    shadow = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    shadow.paste((0, 0, 0, 120), (0, int(size * 0.02)), m)
    shadow = shadow.filter(ImageFilter.GaussianBlur(size * 0.03))
    base = Image.alpha_composite(base, shadow)
    base.paste(f, (0, 0), m)
    base.save(path, 'PNG')
    print('wrote', path, size)


for sz, name, sc in [(192, 'icon-192.png', 0.86), (512, 'icon-512.png', 0.86),
                     (512, 'icon-maskable-512.png', 0.60), (180, 'apple-touch-icon.png', 0.82)]:
    make(sz, '/downloads/meead/' + name, sc)
