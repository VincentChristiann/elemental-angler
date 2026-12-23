class_name FishIcon
extends Control
## Fish portrait framed by rarity: the species' 32x32 sprite when it exists,
## otherwise a code-drawn placeholder tinted by element.

var swimming := false  ## the tail moves (set_fish turns processing on for it)
var fish: FishData
var variant: StringName = &"standard"
var extra_element := -1


static var _recolored: Dictionary = {}  # [texture, variant id] -> Texture2D


## The variant's palette swap: each pixel keeps its light and shade and takes on
## the variant colour (multiplying could never turn a blue fish gold or white).
## The dark outline is left alone.
static func recolored(tex: Texture2D, vd: VariantData) -> Texture2D:
	if vd.tint.a <= 0.0:
		return tex
	var key := [tex, vd.id]
	if not _recolored.has(key):
		var img := tex.get_image()
		img.convert(Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				var lum := c.get_luminance()
				if c.a == 0.0 or lum < 0.12:
					continue
				var k := 0.45 + lum * 0.9
				var target := Color(minf(vd.tint.r * k, 1.0), minf(vd.tint.g * k, 1.0), minf(vd.tint.b * k, 1.0), c.a)
				img.set_pixel(x, y, c.lerp(target, vd.tint.a))
		_recolored[key] = ImageTexture.create_from_image(img)
	return _recolored[key]


func set_fish(f: FishData, p_variant: StringName = &"standard", p_extra := -1) -> void:
	fish = f
	variant = p_variant
	extra_element = p_extra
	set_process(swimming or variant == &"prismatic")
	queue_redraw()


func _process(_d: float) -> void:
	queue_redraw()  # prismatic shimmer


func _draw() -> void:
	if fish == null:
		return
	var vd := FishDatabase.get_variant(variant)
	var s := size * clampf(0.85 * vd.size_scale, 0.55, 1.0)
	var body := Element.color_of(fish.element)
	if variant == &"prismatic":
		body = Color.from_hsv(fmod(Time.get_ticks_msec() / 1500.0, 1.0), 0.6, 1.0)
	elif vd.tint.a > 0.0:
		body = body.lerp(Color(vd.tint.r, vd.tint.g, vd.tint.b), vd.tint.a)
	var origin := (size - s) / 2.0
	var portrait := Art.texture("fish_%s_portrait" % fish.id)
	if portrait != null:
		if variant == &"prismatic":
			draw_texture_rect(portrait, Rect2(origin, s), false, body.lightened(0.35))
		else:
			if swimming:
				FxAnim.swim(self, recolored(portrait, vd), Rect2(origin, s), Time.get_ticks_msec() / 1000.0 * 6.0, 2.5)
			else:
				draw_texture_rect(recolored(portrait, vd), Rect2(origin, s), false)
		draw_rect(Rect2(Vector2.ZERO, size), Rarity.color_of(fish.rarity), false, 1.0)
		return
	var pts := PackedVector2Array()
	for p in [Vector2(0.08, 0.5), Vector2(0.28, 0.3), Vector2(0.58, 0.26), Vector2(0.78, 0.45),
			Vector2(0.95, 0.22), Vector2(0.95, 0.78), Vector2(0.78, 0.55), Vector2(0.58, 0.74),
			Vector2(0.28, 0.7)]:
		pts.append(origin + p * s)
	draw_colored_polygon(pts, body)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, Color("#1b1b2f"), 1.0)
	if fish.is_dual():
		var tail := PackedVector2Array([Vector2(0.78, 0.45), Vector2(0.95, 0.22), Vector2(0.95, 0.78), Vector2(0.78, 0.55)])
		for i in tail.size():
			tail[i] = origin + tail[i] * s
		draw_colored_polygon(tail, Element.color_of(fish.element2))
	if extra_element >= 0:
		draw_colored_polygon(PackedVector2Array([origin + Vector2(0.78, 0.45) * s, origin + Vector2(0.95, 0.22) * s, origin + Vector2(0.95, 0.78) * s, origin + Vector2(0.78, 0.55) * s]), Element.color_of(extra_element))
	draw_circle(origin + Vector2(0.25, 0.46) * s, maxf(1.0, s.x * 0.05), Color.WHITE)
	draw_rect(Rect2(Vector2.ZERO, s), Rarity.color_of(fish.rarity), false, 1.0)
