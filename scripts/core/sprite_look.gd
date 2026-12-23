class_name SpriteLook
extends RefCounted
## Recolours the player sprite to the created character. There is one drawing, so
## colours (skin, hair, outfit, hat) follow the choices and "no hat" trims the
## crown and brim down to a head of hair; hat shapes, hair styles and body types need their own art.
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
	var key := "%s|%d|%d|%d|%d" % [sprite, int(look.get("skin", 1)), int(look.get("hair_color", 2)),
			int(look.get("outfit", 0)), int(look.get("hat", 1))]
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
	if skin_i == 1 and hair_i == 2 and outfit_i == 0 and hat_i == 1:
		return
	var skin: Color = Character.SKIN_TONES[skin_i]
	var hair: Color = Character.HAIR_COLORS[hair_i]
	var outfit: Array = Character.OUTFITS[outfit_i]
	var hat_colors := {2: outfit[1], 3: Color("#e8573a"), 4: Color("#f5d93a"), 5: Color("#3a78e8")}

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
	var bare := hat_i == 0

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
				elif hat_i != 1:
					img.set_pixel(x, y, _shade(c, REF_STRAW, hat_colors[hat_i]))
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
