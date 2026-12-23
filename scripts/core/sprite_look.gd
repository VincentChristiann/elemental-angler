class_name SpriteLook
extends RefCounted
## Dresses the player sprite as the created character. There is one drawing:
## colours are swapped pixel by pixel, other hats and hair styles are painted
## over the trimmed head, and body types widen or narrow it below the neck.
##
## A choice left at its default keeps the sprite's original colours.

## The sprite's own mid tones: a pixel keeps its brightness relative to these.
const REF_SHIRT := Color("#c83440")
const REF_PANTS := Color("#323d5c")
const REF_STRAW := Color("#e9bf79")
const REF_SKIN := Color("#f8bc84")
const REF_HAIR := Color("#9d5b3b")
const OUTLINE := Color("#19182a")

enum Part { OTHER, OUTLINE, SHIRT, PANTS, STRAW, LIGHT, BROWN }

static var _cache: Dictionary = {}


## One frame of a player strip in the character's colours (null as Art.frame).
static func frame(sprite: String, index: int, look: Dictionary) -> Texture2D:
	var tex := Art.texture(sprite)
	if tex == null:
		return null
	var key := "%s|%d|%d|%d|%d|%d|%d" % [sprite, int(look.get("skin", 1)), int(look.get("hair_color", 2)),
			int(look.get("outfit", 0)), int(look.get("hat", 1)), int(look.get("hair", 2)), int(look.get("body", 1))]
	if not _cache.has(key):
		var img := tex.get_image()
		if img == null:  # headless renderers keep no pixels
			return Art.frame(sprite, index)
		img = img.duplicate() as Image
		img.convert(Image.FORMAT_RGBA8)
		var size := Vector2i(Art.frame_size(sprite))
		for i in Art.frame_count(sprite):
			recolor(img, Rect2i(Vector2i(i * size.x, 0), size), look, sprite.get_slice("_", 3))
		_cache[key] = ImageTexture.create_from_image(img)
	var fs := Art.frame_size(sprite)
	var at := AtlasTexture.new()
	at.atlas = _cache[key]
	at.region = Rect2(Vector2(fs.x * posmod(index, maxi(Art.frame_count(sprite), 1)), 0), fs)
	return at


static func part_of(c: Color) -> Part:
	if c.a < 0.5:
		return Part.OTHER
	var h := c.h * 360.0
	if c.v < 0.2:
		return Part.OUTLINE
	if (h >= 335.0 or h < 8.0) and c.s > 0.45:
		return Part.SHIRT
	if h >= 195.0 and h <= 260.0:
		return Part.PANTS
	if h >= 33.0 and c.v > 0.75:
		return Part.STRAW
	return Part.LIGHT if c.v >= 0.72 else Part.BROWN  # light: skin or hat shade


## `ref` mid tone becomes `target`; darker and lighter pixels stay so.
static func _shade(c: Color, ref: Color, target: Color) -> Color:
	var k := c.v / ref.v
	var v := clampf(maxf(target.v, 0.22) * k, 0.0, 1.0)
	var s := target.s if k <= 1.0 else target.s / k
	return Color.from_hsv(target.h, s, v, c.a)


## Recolours one frame of `img` in place. `side` is down, up, left or right.
static func recolor(img: Image, area: Rect2i, look: Dictionary, side: String) -> void:
	var skin_i := int(look.get("skin", 1))
	var hair_i := int(look.get("hair_color", 2))
	var outfit_i := int(look.get("outfit", 0))
	var hat_i := int(look.get("hat", 1))
	var style := int(look.get("hair", 2))
	var body := int(look.get("body", 1))
	if skin_i == 1 and hair_i == 2 and outfit_i == 0 and hat_i == 1 and style == 2 and body == 1:
		return
	var skin: Color = Character.SKIN_TONES[skin_i]
	var hair: Color = Character.HAIR_COLORS[hair_i]
	var outfit: Array = Character.OUTFITS[outfit_i]
	# The hat's top is the first row with a run of straw; everything else is measured from it.
	var top := -1
	for y in range(area.position.y, area.end.y):
		var n := 0
		for x in range(area.position.x, area.end.x):
			if part_of(img.get_pixel(x, y)) == Part.STRAW:
				n += 1
		if n >= 3:
			top = y
			break
	if top < 0:
		return
	# The head's centre and width, read from the face rows.
	var lo := area.end.x
	var hi := area.position.x
	for y in range(top + 9, mini(top + 12, area.end.y)):
		for x in range(area.position.x, area.end.x):
			var p := part_of(img.get_pixel(x, y))
			if p == Part.LIGHT or p == Part.BROWN or p == Part.STRAW:
				lo = mini(lo, x)
				hi = maxi(hi, x)
	var cx := (lo + hi) / 2.0
	var half := clampf((hi - lo) / 2.0, 4.0, 7.0)
	var hat_rows := 10 if side == "up" else 8  # from behind the hat covers more
	var bare := hat_i != 1  # any other headgear is painted on a trimmed head

	if bare:  # whatever stood above the new head line (old outline, brim tips)
		for y in range(area.position.y, mini(top + 3, area.end.y)):
			for x in range(area.position.x, area.end.x):
				if y < top or absf(x - cx) <= half + 3.0:
					img.set_pixel(x, y, Color(0, 0, 0, 0))

	for y in range(top, area.end.y):
		var row := y - top
		for x in range(area.position.x, area.end.x):
			var c := img.get_pixel(x, y)
			var p := part_of(c)
			if p == Part.OTHER:
				continue
			var off := absf(x - cx)
			var on_hat := row < hat_rows - 2 and p != Part.OUTLINE
			if row >= hat_rows - 2 and row < hat_rows:  # under the brim: hair in the middle
				on_hat = (p == Part.STRAW or p == Part.LIGHT) and (off > 6.0 or side == "up" or side != "down")
			if bare and ((row < hat_rows and (row < 3 or off > half + 1.0 - (3.0 if row == 3 else 1.5 if row == 4 else 0.0))) \
					or (row <= hat_rows and p == Part.OUTLINE and off > half + 1.0)):
				img.set_pixel(x, y, Color(0, 0, 0, 0))  # trim the brim
				continue
			if on_hat and p != Part.SHIRT and p != Part.PANTS:
				if bare:  # plain hair with a few darker strands, not the hat's bands
					var strand := 0.75 if posmod(x + row * 2, 5) == 0 else 1.0
					var mid := Color.from_hsv(REF_STRAW.h, REF_STRAW.s, REF_STRAW.v * strand)
					img.set_pixel(x, y, _shade(mid, REF_STRAW, hair))
				continue
			match p:
				Part.SHIRT:
					if outfit_i != 0:
						img.set_pixel(x, y, _shade(c, REF_SHIRT, outfit[1]))
				Part.PANTS:
					if outfit_i != 0:
						img.set_pixel(x, y, _shade(c, REF_PANTS, outfit[2]))
				Part.LIGHT, Part.STRAW:
					if skin_i != 1:
						img.set_pixel(x, y, _shade(c, REF_SKIN, skin))
				Part.BROWN:  # hair around the face; lower down it is leather and boots
					if hair_i != 2 and row < 13 + (2 if side == "up" else 0):
						img.set_pixel(x, y, _shade(c, REF_HAIR, hair))

	if bare:  # close the outline where the brim was cut away
		var edge: Array[Vector2i] = []
		for y in range(top, mini(top + hat_rows, area.end.y)):
			for x in range(area.position.x, area.end.x):
				if img.get_pixel(x, y).a > 0.5:
					continue
				for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
					var at := Vector2i(x, y) + d
					if area.has_point(at):
						var n := img.get_pixelv(at)
						if n.a > 0.5 and part_of(n) != Part.OUTLINE:
							edge.append(Vector2i(x, y))
							break
		for at in edge:
			img.set_pixelv(at, OUTLINE)

	var head := Vector2i(roundi(cx), top)
	_paint_hair(img, area, head, side, style, hat_i, hair, skin)
	if hat_i >= 2:
		var tint: Color = {2: outfit[1], 3: Color("#e8573a"), 4: Color("#f5d93a"), 5: Color("#3a78e8")}[hat_i]
		_paint_hat(img, area, head, side, hat_i, tint)
	if body != 1:
		_reshape(img, area, head, body == 2)


# --- Painted extras -----------------------------------------------------------------
# Positions are relative to `head` = (head centre x, the straw hat's top row):
# the trimmed skull spans rows +3..+9, the eyes sit on row +10, shoulders +13.

## Hat shapes, facing the viewer: C colour, L light, D dark. Bottom row sits on row +9.
const HAT_FRONT := {
	2: ["....CCCCC....", "..CCCLLCCCC..", ".CCCCLCCCCCC.", ".CCCCCCCCCCC.", "DDDDDDDDDDDDD"],       # cap
	3: ["...CCCCCCC...", ".CCCLCCCCCCC.", "CCCCCCCCCCCCC", "DDDDDDDDDDDDD"],                        # bandana
	4: ["....CCCCC....", "..CCLLCCCCC..", ".CCCLCCCCCCC.", ".CCCCCCCCCCC.", ".DDDDDDDDDDD.", "CCCCCCCCCCCCCCC"],  # sou'wester
	5: [".....LL......", "....CCCCC....", "..CCCLCCCCC..", ".CCCCCCCCCCC.", ".DDDDDDDDDDD.", ".DCDCDCDCDCD."],     # beanie
}
## Extra bits to the side view's front (the visor) or back (tails and flaps), as
## [dx from centre facing right, row, width, colour letter].
const HAT_SIDE := {
	2: [[7, 9, 4, "D"]],
	3: [[-10, 9, 3, "C"], [-11, 10, 2, "D"]],
	4: [[-11, 10, 4, "C"], [-11, 11, 2, "D"]],
	5: [],
}


static func _paint_hat(img: Image, area: Rect2i, head: Vector2i, side: String, hat: int, tint: Color) -> void:
	var colours := {"C": tint, "L": tint.lightened(0.35), "D": tint.darkened(0.35)}
	var dots: Dictionary = {}
	var rows: Array = HAT_FRONT[hat]
	for r in rows.size():
		var line: String = rows[r]
		var y := 9 - rows.size() + 1 + r
		for i in line.length():
			if line[i] != ".":
				dots[Vector2i(head.x - line.length() / 2 + i, head.y + y)] = colours[line[i]]
	if side == "left" or side == "right":
		var dir := 1 if side == "right" else -1
		for bit: Array in HAT_SIDE[hat]:
			for i in int(bit[2]):
				dots[Vector2i(head.x + dir * (int(bit[0]) + i), head.y + int(bit[1]))] = colours[bit[3]]
	_stamp(img, area, dots)


static func _paint_hair(img: Image, area: Rect2i, head: Vector2i, side: String, style: int, hat: int, hair: Color, skin: Color) -> void:
	var dots: Dictionary = {}
	var dark := hair.darkened(0.3)
	var back := 0 if side == "down" or side == "up" else (-1 if side == "right" else 1)
	var put := func(x: int, y: int, c: Color) -> void: dots[Vector2i(head.x + x, head.y + y)] = c
	var bare := hat == 0
	match style:
		0, 1:  # bald or buzz cut: recolour the hair on the skull
			if bare:
				for y in range(head.y + 1, head.y + 9):
					for x in range(head.x - 8, head.x + 9):
						var at := Vector2i(x, y)
						if not area.has_point(at):
							continue
						var c := img.get_pixelv(at)
						if c.a > 0.5 and part_of(c) != Part.OUTLINE:
							var scalp := skin if style == 0 else skin.lerp(hair, 0.6 if (x + y) % 2 == 0 else 0.4)
							img.set_pixelv(at, scalp)
		3:  # messy: tufts poking up
			if bare:
				for x: int in [-5, -2, 1, 4]:
					put.call(x, 2, hair)
					put.call(x + 1, 1, hair)
					put.call(x + 1, 2, hair)
		4:  # side part: a bright line and a sweep over one brow
			if bare:
				for i in 5:
					put.call(-4 + i / 2, 3 + i, hair.lightened(0.45))
				for x in range(-3, 5):
					put.call(x, 9, hair)
		5:  # long: down to the shoulders
			for y in range(9, 18):
				if side == "up":
					for x in range(-6, 7):
						put.call(x, y, hair if (x + y) % 4 else dark)
				elif back == 0:
					for x: int in [-7, -6, 6, 7]:
						put.call(x, y, hair if y % 3 else dark)
				else:
					for x in range(3, 8):
						put.call(back * x, y, hair if (x + y) % 4 else dark)
		6, 7:  # ponytail, or a longer braid
			var length := 9 if style == 6 else 13
			for i in length:
				var c := (dark if i % 3 == 2 else hair) if style == 7 else hair
				var wide := 1 if i > length - 3 else 2
				if side == "up":
					for w in wide + 1:
						put.call(-1 + w, 9 + i, c)
				elif back == 0:  # facing us: it rests over one shoulder
					if i >= 3:
						for w in wide:
							put.call(6 + w, 9 + i, c)
				else:
					var out := 7 + mini(i, 3)
					for w in wide:
						put.call(back * (out + w - 1), 8 + i, c)
		8:  # bun
			var at := Vector2i(0, 1) if back == 0 else Vector2i(back * 7, 5)
			if bare or back != 0:
				for y in range(-2, 3):
					for x in range(-3, 4):
						if x * x + y * y * 2 <= 9:
							put.call(at.x + x, at.y + y, hair if y >= 0 else hair.lightened(0.2))
		9:  # afro
			for y in range(-1, 14):
				for x in range(-11, 12):
					var d := Vector2(x / 10.5, (y - 6) / 7.5)
					var face := y >= 8 and absf(x - (-back) * 2) <= 5 and side != "up"
					if d.length() <= 1.0 and not face and (bare or y >= 9):
						put.call(x, y, dark if (x * 3 + y * 5) % 7 == 0 else hair)
	_stamp(img, area, dots)


## Paints `dots` and gives the new shape a dark outline where it meets empty space.
static func _stamp(img: Image, area: Rect2i, dots: Dictionary) -> void:
	for at: Vector2i in dots:
		if area.has_point(at):
			img.set_pixelv(at, dots[at])
	for at: Vector2i in dots:
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
			var n := at + d
			if not dots.has(n) and area.has_point(n) and img.get_pixelv(n).a < 0.5:
				img.set_pixelv(n, OUTLINE)


## Sturdy doubles, and slim drops, a column each side of the middle from the neck down.
static func _reshape(img: Image, area: Rect2i, head: Vector2i, wider: bool) -> void:
	var from := head.y + 12
	var src := img.get_region(Rect2i(area.position.x, from, area.size.x, area.end.y - from))
	var mid := head.x - area.position.x
	for y in src.get_height():
		for x in src.get_width():
			var off := x - mid
			var take := x
			if wider:  # output pixels read from one nearer the middle
				take = x - signi(off) if absi(off) > 3 else x
				take = take - signi(off) if absi(off) > 6 else take
			else:
				take = x + signi(off) if absi(off) >= 3 else x
				take = take + signi(off) if absi(off) >= 5 else take
			var c := src.get_pixel(take, y) if take >= 0 and take < src.get_width() else Color(0, 0, 0, 0)
			img.set_pixel(area.position.x + x, from + y, c)
