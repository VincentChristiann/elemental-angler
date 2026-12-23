"""Turns a large flat-shaded render into a game sprite: downsample without
anti-aliasing, snap to the shared palette, add the shared navy outline.
Also used on SpriteCook output so both sources match the style bible."""
from collections import Counter
from PIL import Image

OUTLINE = "#1b1b2f"  # shared deep navy, same as the code-drawn art

PALETTE = [
    OUTLINE, "#2e2a3f", "#4a4458", "#7d7684", "#b8b6c2", "#f4f4f8",  # navy to white
    "#3f2a1c", "#6b4423", "#8b5a2b", "#b98a52", "#dcb377", "#f1d9a6",  # wood, sand
    "#8b6b3e", "#e8573a", "#a8321f", "#f59a3c", "#f5d93a", "#fff2a1",  # earth, fire, lightning
    "#8fe3f0", "#cdf6fa", "#3a78e8", "#2a4fa8", "#57c2e8", "#1f2f66",  # ice, water
    "#7ccb3b", "#3f8f3a", "#245c3a", "#5b2ba0", "#8e5bd0", "#d77bd0",  # toxic, void
    "#f0b088", "#c97b5a",  # skin
]
assert len(PALETTE) == 32


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def nearest(c):
    return min((rgb(p) for p in PALETTE),
               key=lambda p: sum((a - b) ** 2 for a, b in zip(p, c)))


def downsample(img, size):
    """Each sprite pixel is the most common opaque colour of its block."""
    img = img.convert("RGBA")
    k = img.width // size
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    for y in range(size):
        for x in range(size):
            block = img.crop((x * k, y * k, (x + 1) * k, (y + 1) * k)).getdata()
            solid = [p[:3] for p in block if p[3] >= 128]
            if len(solid) * 2 >= k * k:
                out.putpixel((x, y), nearest(Counter(solid).most_common(1)[0][0]) + (255,))
    return out


def outline(img):
    """One-pixel navy outline on the transparent pixels touching the sprite."""
    out = img.copy()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            if img.getpixel((x, y))[3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and img.getpixel((nx, ny))[3]:
                    out.putpixel((x, y), rgb(OUTLINE) + (255,))
                    break
    return out


def strip(frames):
    out = Image.new("RGBA", (frames[0].width * len(frames), frames[0].height), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.paste(f, (i * f.width, 0))
    return out
