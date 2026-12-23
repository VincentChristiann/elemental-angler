"""Builds icon.png from the game's own art: a reef wrasse leaping from the sea.
Run from the project root: python tools/art/make_icon.py"""
from PIL import Image, ImageDraw

INK = (27, 27, 47, 255)
SIZE = 48  # drawn this small, then scaled up with hard edges

art = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
d = ImageDraw.Draw(art)
d.rounded_rectangle((0, 0, 47, 47), 9, fill=(143, 227, 240, 255))  # sky
d.ellipse((33, 6, 41, 14), fill=(245, 217, 58, 255))               # sun
# Sea, with a lighter crest line.
d.rectangle((0, 33, 47, 47), fill=(58, 120, 232, 255))
d.rectangle((0, 40, 47, 47), fill=(40, 86, 180, 255))
for x in range(0, 48, 8):
    d.line((x, 34, x + 3, 32), fill=(244, 244, 248, 255))
    d.line((x + 3, 32, x + 6, 34), fill=(244, 244, 248, 255))
# Spray under the fish.
for x, y in [(11, 29), (14, 26), (33, 28), (37, 25), (9, 24), (39, 31), (17, 31), (30, 32)]:
    d.rectangle((x, y, x + 1, y + 1), fill=(244, 244, 248, 255))
fish = Image.open("assets/art/fish/fish_reef_wrasse_portrait.png").convert("RGBA")
fish = fish.rotate(-22, Image.NEAREST, expand=True)  # nose up (it faces left)
art.alpha_composite(fish, ((SIZE - fish.width) // 2, 16 - fish.height // 2 + 2))
# Clip to the rounded badge and outline it.
mask = Image.new("L", art.size, 0)
ImageDraw.Draw(mask).rounded_rectangle((0, 0, 47, 47), 9, fill=255)
art.putalpha(mask)
ImageDraw.Draw(art).rounded_rectangle((0, 0, 47, 47), 9, outline=INK, width=2)
art.resize((SIZE * 6, SIZE * 6), Image.NEAREST).save("icon.png")
