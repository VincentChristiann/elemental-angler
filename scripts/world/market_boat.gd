class_name MarketBoat
extends Node2D
## The floating market moored beside every dock. [F] from the dock, or row up
## to it, and step aboard. Origin is the middle of the hull at the waterline.

## How close your own boat must be to step across.
const ROW_REACH := 62.0
## The water the hull takes up, so you can't row through it.
const FOOTPRINT := Rect2(-37, -14, 74, 24)

var interact_range := 54.0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("market_boat")


func prompt_text() -> String:
	return "Step aboard the market boat"


func interact(_player: Node) -> void:
	GameState.interior_requested.emit(&"market", self)


func blocks(world_pos: Vector2) -> bool:
	return FOOTPRINT.has_point(world_pos - global_position)


func _process(_delta: float) -> void:
	if Screen.sees(self):
		queue_redraw()  # idle bob


func _draw() -> void:
	var ink := Color("#1b1b2f")
	var bob := roundf(Sea.bob(global_position) * 0.6)  # heavy: rides lower than your boat
	var tex := Art.texture("boat_market")
	if tex != null:
		draw_rect(Rect2(-48, -1, 14, 4), Color("#8a5a32"))  # gangplank to the dock
		draw_texture(tex, Vector2(-tex.get_width() / 2.0, 12.0 - tex.get_height() + bob))
		_draw_sign(-tex.get_height() + 9.0 + bob)
		return
	draw_rect(Rect2(-42, -1, 8, 4), Color("#8a5a32"))  # gangplank to the dock
	var hull := PackedVector2Array([Vector2(-36, -8 + bob), Vector2(36, -8 + bob), Vector2(28, 9 + bob), Vector2(-28, 9 + bob)])
	draw_colored_polygon(hull, Color("#8a5a32"))
	hull.append(hull[0])
	draw_polyline(hull, ink, 1.0)
	draw_rect(Rect2(-34, -11 + bob, 68, 6), Color("#c08a4a"))
	draw_rect(Rect2(-34, -11 + bob, 68, 6), ink, false, 1.0)
	for x: float in [-30.0, 6.0]:  # two striped stalls
		draw_rect(Rect2(x + 1, -27 + bob, 2, 16), ink)
		draw_rect(Rect2(x + 21, -27 + bob, 2, 16), ink)
		for i in 6:
			draw_rect(Rect2(x + i * 4, -33 + bob, 4, 8), Color("#e8573a") if i % 2 == 0 else Color("#f4f4f8"))
		draw_rect(Rect2(x, -33 + bob, 24, 8), ink, false, 1.0)
		draw_rect(Rect2(x + 4, -17 + bob, 16, 6), Color("#6b4423"))
	_draw_sign(-36.0 + bob)


func _draw_sign(y: float) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, Vector2(-18, y), "MARKET", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 3, Color("#1b1b2f"))
	draw_string(font, Vector2(-18, y), "MARKET", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#f5d93a"))
