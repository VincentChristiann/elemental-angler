class_name FishIcon
extends Control
## Placeholder fish portrait, tinted by element and framed by rarity.
## Replace with the real 32x32 fish sprite once SpriteCook art exists.

var fish: FishData


func set_fish(f: FishData) -> void:
	fish = f
	queue_redraw()


func _draw() -> void:
	if fish == null:
		return
	var s := size
	var body := Element.color_of(fish.element)
	var pts := PackedVector2Array()
	for p in [Vector2(0.08, 0.5), Vector2(0.28, 0.3), Vector2(0.58, 0.26), Vector2(0.78, 0.45),
			Vector2(0.95, 0.22), Vector2(0.95, 0.78), Vector2(0.78, 0.55), Vector2(0.58, 0.74),
			Vector2(0.28, 0.7)]:
		pts.append(p * s)
	draw_colored_polygon(pts, body)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, Color("#1b1b2f"), 1.0)
	if fish.is_dual():
		var tail := PackedVector2Array([Vector2(0.78, 0.45), Vector2(0.95, 0.22), Vector2(0.95, 0.78), Vector2(0.78, 0.55)])
		for i in tail.size():
			tail[i] *= s
		draw_colored_polygon(tail, Element.color_of(fish.element2))
	draw_circle(Vector2(0.25, 0.46) * s, maxf(1.0, s.x * 0.05), Color.WHITE)
	draw_rect(Rect2(Vector2.ZERO, s), Rarity.color_of(fish.rarity), false, 1.0)
