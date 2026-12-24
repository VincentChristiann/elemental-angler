class_name Camp
extends Node2D
## A campfire with a tent. [F] to sleep, rest, or cook and eat your catch.
## Origin is the fire.

var region_id: StringName
var interact_range := 34.0
var _t := 0.0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("camp")


func prompt_text() -> String:
	return "Camp: sleep, cook and eat"


func interact(_player: Node) -> void:
	GameState.camp_opened.emit()


func _process(delta: float) -> void:
	_t += delta
	if Screen.sees(self):
		queue_redraw()


func _draw() -> void:
	var ink := Color("#1b1b2f")
	# Tent, behind and to the left.
	var tent := PackedVector2Array([Vector2(-34, 2), Vector2(-21, -22), Vector2(-8, 2)])
	draw_colored_polygon(tent, Color("#c9a26a"))
	draw_colored_polygon(PackedVector2Array([Vector2(-27, 2), Vector2(-21, -13), Vector2(-15, 2)]), Color("#4a3426"))
	draw_polyline(PackedVector2Array([tent[0], tent[1], tent[2], tent[0]]), ink, 1.0)
	draw_line(Vector2(-21, -22), Vector2(-21, -26), ink, 1.0)
	# Bedroll on the other side.
	draw_rect(Rect2(12, -6, 20, 9), Color("#7a3a4a"))
	draw_rect(Rect2(12, -6, 6, 9), Color("#e8d8a8"))
	draw_rect(Rect2(12, -6, 20, 9), ink, false, 1.0)
	# Ring of stones, logs and a flickering fire.
	for i in 8:
		draw_circle(Vector2.from_angle(TAU * i / 8.0) * Vector2(8, 4), 2.0, Color("#8a8a98"))
	draw_line(Vector2(-6, 1), Vector2(6, -3), Color("#6b4423"), 3.0)
	draw_line(Vector2(-6, -3), Vector2(6, 1), Color("#6b4423"), 3.0)
	for flame: Array in [[0.0, 11.0, "#e8573a"], [-2.5, 7.0, "#ff9a3a"], [2.5, 8.0, "#ff9a3a"], [0.0, 5.0, "#f5d93a"]]:
		var tall: float = flame[1] + roundf(sin(_t * 11.0 + flame[0] * 2.0) * 1.5)
		var x: float = flame[0]
		draw_colored_polygon(PackedVector2Array([Vector2(x - 3, -1), Vector2(x + sin(_t * 7.0 + x), -1 - tall), Vector2(x + 3, -1)]), Color(flame[2]))
	for i in 3:  # smoke
		var up := fposmod(_t * 0.5 + i / 3.0, 1.0)
		draw_circle(Vector2(sin(up * 7.0 + i) * 3.0, -13.0 - up * 18.0), 1.5 + up * 2.0, Color(0.85, 0.85, 0.9, 0.35 * (1.0 - up)))
