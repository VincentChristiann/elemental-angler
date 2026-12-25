class_name TideBell
extends Node2D
## The bell frame on Coral Isles: silent and rusted, or ringing.

var interact_range := 30.0
var _t := 0.0


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("tide_bell")


func prompt_text() -> String:
	return "The Bell of Tides"


func interact(_player: Node) -> void:
	StoryTalk.bell()


func _process(delta: float) -> void:
	_t += delta
	if Screen.sees(self):
		queue_redraw()


func _draw() -> void:
	var ink := Color("#1b1b2f")
	var rung := Story.flag("bell")
	var wood := Color("#8a5a32") if rung else Color("#5a4a44")
	draw_circle(Vector2(0, -2), 15.0, Color(0, 0, 0, 0.18))
	for x: float in [-15.0, 11.0]:
		draw_rect(Rect2(x - 1, -41, 6, 42), ink)
		draw_rect(Rect2(x, -40, 4, 40), wood)
	draw_rect(Rect2(-19, -46, 38, 8), ink)
	draw_rect(Rect2(-18, -45, 36, 6), wood)
	var swing := sin(_t * 2.5) * 0.22 if rung else 0.0
	draw_set_transform(Vector2(0, -38), swing)
	var metal := Color("#e0b040") if rung else Color("#55705f")
	var shape := PackedVector2Array([Vector2(-5, 2), Vector2(5, 2), Vector2(7, 14), Vector2(11, 20), Vector2(-11, 20), Vector2(-7, 14)])
	draw_colored_polygon(shape, metal)
	draw_polyline(shape + PackedVector2Array([shape[0]]), ink, 1.0)
	draw_rect(Rect2(-2, 20, 4, 4), ink)
	draw_line(Vector2(-4, 5), Vector2(-5, 16), metal.lightened(0.35), 1.0)
	draw_set_transform(Vector2.ZERO)
	if rung:
		for i in 2:
			var k := fposmod(_t * 0.5 + i * 0.5, 1.0)
			draw_arc(Vector2(0, -26), 14.0 + k * 22.0, -PI * 0.85, -PI * 0.15, 12, Color(1, 0.95, 0.6, 1.0 - k), 1.0)
	else:  # the grey ribbon
		draw_rect(Rect2(12, -30, 2, 9), Color("#b8bcc8"))
