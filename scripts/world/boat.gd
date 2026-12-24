class_name Boat
extends Node2D
## Your boat. It waits past the end of the dock; [F] boards it. While you are
## aboard the Player draws it and this node is hidden; getting off leaves the
## boat where you stopped. Origin is the waterline centre.

const SPRITES: Array[String] = ["rowboat", "skiff", "sloop", "galleon"]
## Tall boats sit higher in their frame, so the sprite is raised by this much.
const SPRITE_LIFT: Array[float] = [3.0, 4.0, 10.0, 16.0]
## Where the sailor's feet go, relative to the waterline centre.
const SEAT: Array[float] = [6.0, 6.0, 6.0, -2.0]
## Half-size of the area of water the hull needs, per tier.
const HULL: Array[Vector2] = [Vector2(12, 7), Vector2(13, 7), Vector2(14, 8), Vector2(22, 10)]

var interact_range := 48.0
var heading := Vector2.RIGHT


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("boat")
	GameState.equipment_changed.connect(queue_redraw)


static func tier() -> int:
	return clampi(GameState.boat.tier, 0, SPRITES.size() - 1)


func prompt_text() -> String:
	return "Board your %s" % GameState.boat.display_name


func interact(player: Node) -> void:
	(player as Player).board(self)


func _process(_delta: float) -> void:
	if visible:
		if Screen.sees(self):
			queue_redraw()  # idle bob


func _draw() -> void:
	draw_set_transform(Vector2(0, Sea.bob(global_position)), Sea.tilt(global_position))  # rides the swell
	paint(self, heading, false)
	draw_set_transform(Vector2.ZERO)


## Draws the current boat at the origin of `ci`. `rowing` alternates the two
## frames; at rest the boat holds one frame and bobs gently.
static func paint(ci: CanvasItem, facing: Vector2, rowing: bool) -> void:
	var t := tier()
	var bob := 0.0 if rowing else roundf(sin(Time.get_ticks_msec() / 400.0))
	var side := "down" if facing == Vector2.DOWN else "up" if facing == Vector2.UP else "left" if facing == Vector2.LEFT else "right"
	var index := int(Time.get_ticks_msec() / 300) % 2 if rowing else 0
	var sprite := Art.frame("boat_%s_%s" % [SPRITES[t], side], index)
	if sprite != null:
		ci.draw_texture(sprite, -sprite.get_size() / 2.0 - Vector2(0, SPRITE_LIFT[t] - bob))
		return
	_paint_placeholder(ci, t, bob)


static func _paint_placeholder(ci: CanvasItem, t: int, bob: float) -> void:
	var outline := Color("#1b1b2f")
	var hull := Color("#a8743c")
	if t >= 3:  # Galleon: big hull, two masts
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-26, -8 + bob), Vector2(26, -8 + bob),
				Vector2(18, 8 + bob), Vector2(-18, 8 + bob)]), Color("#6b4423"))
		for mx in [-9.0, 9.0]:
			ci.draw_rect(Rect2(mx - 1, -38 + bob, 2, 31), Color("#4a2f18"))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(mx + 1, -38 + bob), Vector2(mx + 15, -12 + bob), Vector2(mx + 1, -12 + bob)]), Color("#f4f4f8"))
		ci.draw_polyline(PackedVector2Array([Vector2(-26, -8 + bob), Vector2(-18, 8 + bob), Vector2(18, 8 + bob), Vector2(26, -8 + bob)]), outline, 1.0)
	elif t == 0:  # Rowboat: tiny
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-9, -3 + bob), Vector2(9, -3 + bob),
				Vector2(6, 4 + bob), Vector2(-6, 4 + bob)]), Color("#b98a52"))
		ci.draw_polyline(PackedVector2Array([Vector2(-9, -3 + bob), Vector2(-6, 4 + bob), Vector2(6, 4 + bob), Vector2(9, -3 + bob)]), outline, 1.0)
		ci.draw_line(Vector2(-3, -2 + bob), Vector2(8, 5 + bob), Color("#6b4423"), 1.0)
	elif t >= 2:  # Sloop: longer hull, mast and sail
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-20, -6 + bob), Vector2(20, -6 + bob),
				Vector2(14, 6 + bob), Vector2(-14, 6 + bob)]), Color("#8b5a2b"))
		ci.draw_rect(Rect2(-1, -30 + bob, 2, 25), Color("#6b4423"))
		ci.draw_colored_polygon(PackedVector2Array([Vector2(1, -30 + bob), Vector2(16, -8 + bob), Vector2(1, -8 + bob)]), Color("#f4f4f8"))
		ci.draw_polyline(PackedVector2Array([Vector2(-20, -6 + bob), Vector2(-14, 6 + bob), Vector2(14, 6 + bob), Vector2(20, -6 + bob)]), outline, 1.0)
	else:  # Skiff
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-14, -4 + bob), Vector2(14, -4 + bob),
				Vector2(9, 5 + bob), Vector2(-9, 5 + bob)]), hull)
		ci.draw_polyline(PackedVector2Array([Vector2(-14, -4 + bob), Vector2(-9, 5 + bob), Vector2(9, 5 + bob), Vector2(14, -4 + bob)]), outline, 1.0)
		ci.draw_rect(Rect2(-6, -6 + bob, 12, 2), Color("#6b4423"))
