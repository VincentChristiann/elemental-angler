class_name Home
extends Node2D
## A building site: the island inn, an islander's house or a plot of yours.
## Origin is the middle of the doorstep.

enum Owner { INN, NEIGHBOUR, YOU }

var owner_kind := Owner.YOU
var region_id: StringName
var plot := 0
var interact_range := 30.0

var _t := 0.0
var _body: StaticBody2D


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("home")


## 0..1 built, or -1 for bare ground.
func stage() -> float:
	match owner_kind:
		Owner.INN:
			return 1.0
		Owner.NEIGHBOUR:
			return Housing.neighbour_progress(plot)
	var home := Housing.at(region_id, plot)
	return -1.0 if home.is_empty() else Housing.progress(home["start"], Housing.BUILD[StringName(home["kind"])]["days"])


func kind() -> StringName:
	if owner_kind == Owner.INN:
		return Housing.LODGE
	if owner_kind == Owner.NEIGHBOUR:
		return Housing.HOUSE
	return StringName(Housing.at(region_id, plot).get("kind", ""))


## Which room is behind the door.
func room_kind() -> StringName:
	match owner_kind:
		Owner.INN:
			return &"inn"
		Owner.NEIGHBOUR:
			return &"neighbour"
	return &"lodge" if kind() == Housing.LODGE else &"house"


func prompt_text() -> String:
	var done := stage()
	match owner_kind:
		Owner.INN:
			return "Enter the island lodge (%d coins a night)" % Housing.INN_PRICE
		Owner.NEIGHBOUR:
			return "Visit the neighbours" if done >= 1.0 else "An islander is building here" if done >= 0.0 else "A vacant lot"
	if done < 0.0:
		return "Build a house or lodge"
	if done < 1.0:
		return "Check the building work"
	return "Enter your house" if kind() == Housing.HOUSE else "Enter your lodge"


func interact(_player: Node) -> void:
	if stage() >= 1.0:
		GameState.interior_requested.emit(room_kind(), self)
	else:
		GameState.home_opened.emit(self)


func _process(delta: float) -> void:
	_t += delta
	var solid := stage() >= 0.0
	if solid and _body == null:
		_body = StaticBody2D.new()
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(44, 14)
		rect.size.x = 62.0 if kind() == Housing.LODGE else 44.0
		shape.shape = rect
		shape.position = Vector2(0, -11)
		_body.add_child(shape)
		add_child(_body)
	if Screen.sees(self):
		queue_redraw()


func _sprite() -> String:
	var roles: Dictionary = IslandMap.ROLES.get(region_id, {})
	return "building_shop_1" if roles.is_empty() else "prop_%s" % roles["landmark"]


func _draw() -> void:
	var ink := Color("#1b1b2f")
	var done := stage()
	var font := ThemeDB.fallback_font
	if done < 0.0:
		if owner_kind != Owner.YOU:
			return
		for corner: Vector2 in [Vector2(-24, -24), Vector2(24, -24), Vector2(-24, 0), Vector2(24, 0)]:
			draw_rect(Rect2(corner - Vector2(1, 6), Vector2(3, 8)), Color("#8a5a32"))
		draw_rect(Rect2(-24, -24, 48, 24), Color(1, 1, 1, 0.25), false, 1.0)
		draw_string_outline(font, Vector2(-30, -10), "BUILD HERE", HORIZONTAL_ALIGNMENT_CENTER, 60, 7, 3, ink)
		draw_string(font, Vector2(-30, -10), "BUILD HERE", HORIZONTAL_ALIGNMENT_CENTER, 60, 7, Color("#f5d93a"))
		return
	if done < 1.0:
		_draw_works(done, ink, font)
		return
	var tex: Texture2D = null if kind() == Housing.LODGE else Art.texture(_sprite())
	if kind() == Housing.LODGE:
		_draw_lodge(ink, font)
	elif tex != null:
		draw_texture(tex, Vector2(-tex.get_width() / 2.0, -tex.get_height()))
	else:
		draw_rect(Rect2(-22, -26, 44, 26), Color("#a8743c"))
		draw_colored_polygon(PackedVector2Array([Vector2(-26, -26), Vector2(0, -44), Vector2(26, -26)]), Color("#7a3a34"))
		draw_rect(Rect2(-5, -14, 10, 14), Color("#4a3426"))
	var label := ("YOUR LODGE" if owner_kind == Owner.YOU else "") if kind() == Housing.LODGE \
			else "YOURS" if owner_kind == Owner.YOU else ""
	if label != "":
		draw_string_outline(font, Vector2(-30, 9), label, HORIZONTAL_ALIGNMENT_CENTER, 60, 7, 3, ink)
		draw_string(font, Vector2(-30, 9), label, HORIZONTAL_ALIGNMENT_CENTER, 60, 7, Color("#f5d93a"))
	if TimeManager.is_night():  # someone is asleep inside
		for x: float in [-14.0, 10.0]:
			draw_rect(Rect2(x, -16 if kind() != Housing.LODGE else -18, 5, 6), Color(1.0, 0.85, 0.4, 0.9))
		for i in 3:
			var up := fposmod(_t * 0.4 + i / 3.0, 1.0)
			draw_string(font, Vector2(8 + up * 8.0, -44 - up * 14.0), "z", HORIZONTAL_ALIGNMENT_LEFT, -1, 6 + int(up * 4.0), Color(1, 1, 1, 1.0 - up))


## A long timber lodge: a row of windows, a porch door and a sign.
func _draw_lodge(ink: Color, font: Font) -> void:
	var wall := Color("#b98350")
	draw_rect(Rect2(-32, -28, 64, 28), wall)
	for y in range(-23, 0, 6):
		draw_line(Vector2(-32, y), Vector2(32, y), Color("#8a5a32"), 1.0)
	draw_rect(Rect2(-32, -28, 64, 28), ink, false, 1.0)
	var roof := PackedVector2Array([Vector2(-37, -27), Vector2(-26, -46), Vector2(26, -46), Vector2(37, -27)])
	draw_colored_polygon(roof, Color("#3f6f8a") if owner_kind == Owner.INN else Color("#8a3a34"))
	draw_polyline(PackedVector2Array([roof[0], roof[1], roof[2], roof[3], roof[0]]), ink, 1.0)
	for x: float in [-26.0, -16.0, 11.0, 21.0]:
		draw_rect(Rect2(x, -20, 6, 8), ink)
		draw_rect(Rect2(x + 1, -19, 4, 6), Color("#ffd97a") if TimeManager.is_night() else Color("#9fd8e8"))
	draw_rect(Rect2(-6, -18, 12, 18), Color("#4a3426"))
	draw_rect(Rect2(-6, -18, 12, 18), ink, false, 1.0)
	draw_rect(Rect2(-15, -38, 30, 10), Color("#e8d8a8"))
	draw_rect(Rect2(-15, -38, 30, 10), ink, false, 1.0)
	draw_string(font, Vector2(-15, -30), "LODGE", HORIZONTAL_ALIGNMENT_CENTER, 30, 7, ink)


## Foundations, then the frame, then walls going up, with someone hammering.
func _draw_works(done: float, ink: Color, font: Font) -> void:
	draw_rect(Rect2(-26, -6, 52, 8), Color("#8a8a98"))
	draw_rect(Rect2(-26, -6, 52, 8), ink, false, 1.0)
	if done > 0.2:
		for x in [-24.0, -8.0, 8.0, 22.0]:
			draw_rect(Rect2(x, -36, 3, 30), Color("#a8743c"))
		draw_rect(Rect2(-24, -36, 49, 3), Color("#a8743c"))
	if done > 0.55:
		var high := lerpf(4.0, 28.0, (done - 0.55) / 0.45)
		draw_rect(Rect2(-23, -6 - high, 46, high), Color("#c99a5a"))
		for row in int(high / 5.0):
			draw_line(Vector2(-23, -11 - row * 5), Vector2(23, -11 - row * 5), Color("#8a5a32"), 1.0)
	if done > 0.8:
		draw_colored_polygon(PackedVector2Array([Vector2(-28, -34), Vector2(0, -50), Vector2(0, -34)]), Color("#7a3a34"))
	draw_rect(Rect2(30, -5, 12, 5), Color("#8a5a32"))  # a stack of timber
	draw_rect(Rect2(31, -9, 10, 4), Color("#a8743c"))
	if not TimeManager.is_night():
		var builder := SpriteLook.frame("player_default_idle_left", int(_t * 6.0), Town.look(_rng()))
		if builder != null:
			draw_texture(builder, Vector2(26 - builder.get_width() / 2.0, 6 - builder.get_height()))
		FxAnim.gavel(self, Vector2(20, -10), _t * 2.0)
	draw_string_outline(font, Vector2(-30, -55), "%d%%" % int(done * 100.0), HORIZONTAL_ALIGNMENT_CENTER, 60, 8, 3, ink)
	draw_string(font, Vector2(-30, -55), "%d%%" % int(done * 100.0), HORIZONTAL_ALIGNMENT_CENTER, 60, 8, Color.WHITE)


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s/%d/%d" % [region_id, plot, owner_kind])
	return rng
