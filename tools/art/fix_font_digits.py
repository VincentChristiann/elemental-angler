"""Rebuilds assets/fonts/PixelifySans.ttf from the upstream variable font: the
regular weight, with a squared-off "5" and "2" (the originals read as "S" and its mirror at
UI sizes).

    python fix_font_digits.py "PixelifySans[wght].ttf" ../../assets/fonts/PixelifySans.ttf

Needs fonttools. Upstream: google/fonts, ofl/pixelifysans (SIL OFL 1.1).
"""
import sys

from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

# On the font's own pixel grid: flat top, straight left side down to the middle.
FIVE = [(151, -12), (151, 78), (60, 78), (60, 179), (161, 179), (161, 88), (423, 88), (423, 260),
        (60, 260), (60, 631), (525, 631), (525, 530), (161, 530), (161, 359), (433, 359), (433, 270),
        (525, 270), (525, 78), (433, 78), (433, -12)]

# Its mirror image: a flat foot and a straight left side up to the middle.
TWO = [(60, -12), (60, 270), (151, 270), (151, 359), (423, 359), (423, 530), (161, 530), (161, 440),
       (60, 440), (60, 540), (151, 540), (151, 631), (433, 631), (433, 540), (525, 540), (525, 350),
       (433, 350), (433, 260), (161, 260), (161, 88), (525, 88), (525, -12)]

font = TTFont(sys.argv[1])
instantiateVariableFont(font, {"wght": 400}, inplace=True)
for name, points in {"five": FIVE, "two": TWO}.items():
    pen = TTGlyphPen(None)
    pen.moveTo(points[0])
    for point in points[1:]:
        pen.lineTo(point)
    pen.closePath()
    font["glyf"][name] = pen.glyph()
font.save(sys.argv[2])
