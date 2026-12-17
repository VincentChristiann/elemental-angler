class_name PriceGraph
extends Control
## Tiny 7-day price line for the market board.

var values: Array[int] = []


func _init() -> void:
	custom_minimum_size = Vector2(70, 14)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#1b1f3a"))
	if values.size() < 2:
		draw_string(ThemeDB.fallback_font, Vector2(3, 10), "-", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#6a6f94"))
		return
	var lo: int = values.min()
	var hi: int = values.max()
	var span := maxf(float(hi - lo), 1.0)
	var pts := PackedVector2Array()
	for i in values.size():
		pts.append(Vector2(2.0 + float(i) * (size.x - 4.0) / float(values.size() - 1),
				size.y - 2.0 - float(values[i] - lo) / span * (size.y - 4.0)))
	var up := values[-1] >= values[0]
	draw_polyline(pts, Color("#6cc060") if up else Color("#e8573a"), 1.0)
