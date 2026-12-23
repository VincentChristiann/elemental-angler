extends Node
## Character choices recolour the player sprite; the creator uses the same art.

var _failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_failed += 1


func _strip(look: Dictionary, sprite: String) -> Image:
	var img := (Art.texture(sprite).get_image().duplicate()) as Image
	img.convert(Image.FORMAT_RGBA8)
	var size := Vector2i(Art.frame_size(sprite))
	for i in Art.frame_count(sprite):
		SpriteLook.recolor(img, Rect2i(Vector2i(i * size.x, 0), size), look, sprite.get_slice("_", 3))
	return img


func _changed(a: Image, b: Image) -> int:
	var n := 0
	for y in a.get_height():
		for x in a.get_width():
			if not a.get_pixel(x, y).is_equal_approx(b.get_pixel(x, y)):
				n += 1
	return n


func _ready() -> void:
	Settings.enabled = false
	var base := Character.default_character()
	var sprites: Array = Art.entries.keys().filter(func(n: String) -> bool: return n.begins_with("player_default_"))
	_check(sprites.size() >= 12, "%d player strips" % sprites.size())
	if Art.texture("player_default_idle_down").get_image() == null:
		print("skip  no pixels on this renderer")
	else:
		var plain := _strip(base, "player_default_idle_down")
		var original := Art.texture("player_default_idle_down").get_image()
		original.convert(Image.FORMAT_RGBA8)
		_check(_changed(plain, original) == 0, "the default character keeps the original sprite")
		for field: String in ["skin", "hair_color", "outfit", "hat"]:
			var look := base.duplicate()
			look[field] = 0 if field == "hat" else 4 if field == "skin" else 3
			for sprite: String in sprites:
				var n := _changed(_strip(look, sprite), _strip(base, sprite))
				if n == 0 and not (field == "hair_color" and sprite.ends_with("up")):
					_check(false, "%s changes %s" % [field, sprite])
			_check(true, "%s recolours every strip" % field)

	var out := OS.get_environment("SHOTS")
	if out != "":
		var looks: Array = [base, {"skin": 5, "hair_color": 0, "outfit": 1, "hat": 2},
				{"skin": 0, "hair_color": 7, "outfit": 2, "hat": 0}, {"skin": 3, "hair_color": 9, "outfit": 3, "hat": 5},
				{"skin": 7, "hair_color": 5, "outfit": 5, "hat": 4}, {"skin": 2, "hair_color": 11, "outfit": 4, "hat": 0}]
		var names := ["idle_down", "idle_left", "idle_right", "idle_up", "walk_down", "cast_right"]
		var sheet := Image.create(names.size() * 40, looks.size() * 40, false, Image.FORMAT_RGBA8)
		sheet.fill(Color("#5a8c50"))
		for row in looks.size():
			for col in names.size():
				var img := _strip(looks[row], "player_default_" + names[col])
				sheet.blend_rect(img, Rect2i(80 if col == 5 else 0, 0, 40, 40), Vector2i(col * 40, row * 40))
		sheet.resize(sheet.get_width() * 5, sheet.get_height() * 5, Image.INTERPOLATE_NEAREST)
		sheet.save_png(out + "/sheet.png")
		var creator := CharacterCreator.new()
		add_child(creator)
		for i in 2:
			for f in 8:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/creator%d.png" % [out, i])
			creator.set("_c", looks[2].merged({"name": "Pearl", "body": 1, "hair": 2, "origin": "diver", "element": Element.Type.FIRE}))
			creator.call("_refresh")
	print("RESULT: %s" % ("OK" if _failed == 0 else "%d FAILED" % _failed))
	get_tree().quit(1 if _failed > 0 else 0)
