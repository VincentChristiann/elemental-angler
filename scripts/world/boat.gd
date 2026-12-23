class_name Boat
extends Node2D
## Your boat, moored past the end of the dock. Only exists once you own one.
## Interact with [F] to open the travel menu. Origin is the waterline centre.

const SPRITES: Array[String] = ["rowboat", "skiff", "sloop", "galleon"]
const SPRITE_LIFT: Array[float] = [0.0, 0.0, 5.0, 9.0]

var interact_range := 44.0


func _ready() -> void:
	add_to_group("interactable")
	GameState.equipment_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	visible = true
	queue_redraw()


func prompt_text() -> String:
	return "Sail somewhere"


func interact(_player: Node) -> void:
	GameState.travel_opened.emit(self)


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()  # idle bob


func _draw() -> void:
	var tier := clampi(GameState.boat.tier, 0, SPRITES.size() - 1)
	var sprite := Art.frame("boat_%s_right" % SPRITES[tier], int(Time.get_ticks_msec() / 500))
	if sprite != null:
		# Tall boats sit higher in their frame, so the hull stays on the water.
		draw_texture(sprite, -sprite.get_size() / 2.0 - Vector2(0, SPRITE_LIFT[tier]))  # the bob is in the frames
		return
	var bob := sin(Time.get_ticks_msec() / 400.0) * 1.0
	var outline := Color("#1b1b2f")
	var hull := Color("#a8743c")
	if GameState.boat.tier >= 3:  # Galleon: big hull, two masts
		draw_colored_polygon(PackedVector2Array([Vector2(-26, -8 + bob), Vector2(26, -8 + bob),
				Vector2(18, 8 + bob), Vector2(-18, 8 + bob)]), Color("#6b4423"))
		for mx in [-9.0, 9.0]:
			draw_rect(Rect2(mx - 1, -38 + bob, 2, 31), Color("#4a2f18"))
			draw_colored_polygon(PackedVector2Array([Vector2(mx + 1, -38 + bob), Vector2(mx + 15, -12 + bob), Vector2(mx + 1, -12 + bob)]), Color("#f4f4f8"))
		draw_polyline(PackedVector2Array([Vector2(-26, -8 + bob), Vector2(-18, 8 + bob), Vector2(18, 8 + bob), Vector2(26, -8 + bob)]), outline, 1.0)
	elif GameState.boat.tier == 0:  # Rowboat: tiny
		draw_colored_polygon(PackedVector2Array([Vector2(-9, -3 + bob), Vector2(9, -3 + bob),
				Vector2(6, 4 + bob), Vector2(-6, 4 + bob)]), Color("#b98a52"))
		draw_polyline(PackedVector2Array([Vector2(-9, -3 + bob), Vector2(-6, 4 + bob), Vector2(6, 4 + bob), Vector2(9, -3 + bob)]), outline, 1.0)
		draw_line(Vector2(-3, -2 + bob), Vector2(8, 5 + bob), Color("#6b4423"), 1.0)
	elif GameState.boat.tier >= 2:  # Sloop: longer hull, mast and sail
		draw_colored_polygon(PackedVector2Array([Vector2(-20, -6 + bob), Vector2(20, -6 + bob),
				Vector2(14, 6 + bob), Vector2(-14, 6 + bob)]), Color("#8b5a2b"))
		draw_rect(Rect2(-1, -30 + bob, 2, 25), Color("#6b4423"))
		draw_colored_polygon(PackedVector2Array([Vector2(1, -30 + bob), Vector2(16, -8 + bob), Vector2(1, -8 + bob)]), Color("#f4f4f8"))
		draw_polyline(PackedVector2Array([Vector2(-20, -6 + bob), Vector2(-14, 6 + bob), Vector2(14, 6 + bob), Vector2(20, -6 + bob)]), outline, 1.0)
	else:  # Skiff
		draw_colored_polygon(PackedVector2Array([Vector2(-14, -4 + bob), Vector2(14, -4 + bob),
				Vector2(9, 5 + bob), Vector2(-9, 5 + bob)]), hull)
		draw_polyline(PackedVector2Array([Vector2(-14, -4 + bob), Vector2(-9, 5 + bob), Vector2(9, 5 + bob), Vector2(14, -4 + bob)]), outline, 1.0)
		draw_rect(Rect2(-6, -6 + bob, 12, 2), Color("#6b4423"))
