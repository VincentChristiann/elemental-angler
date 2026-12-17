class_name ElementShape
extends RefCounted
## One simple shape per element, so colour is never the only cue (colorblind option).
##   Fire: triangle up    Ice: diamond    Earth: square   Lightning: bolt
##   Water: circle        Toxic: triangle down            Void: ring

static func draw(ci: CanvasItem, element: int, c: Vector2, r: float, col: Color) -> void:
	var outline := Color("#1b1b2f")
	var pts := PackedVector2Array()
	match element:
		Element.Type.FIRE:
			pts = PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, r), c + Vector2(-r, r)])
		Element.Type.TOXIC:
			pts = PackedVector2Array([c + Vector2(0, r), c + Vector2(r, -r), c + Vector2(-r, -r)])
		Element.Type.ICE:
			pts = PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
		Element.Type.EARTH:
			pts = PackedVector2Array([c + Vector2(-r, -r), c + Vector2(r, -r), c + Vector2(r, r), c + Vector2(-r, r)])
		Element.Type.LIGHTNING:
			pts = PackedVector2Array([c + Vector2(r * 0.3, -r), c + Vector2(-r * 0.7, r * 0.15), c + Vector2(-r * 0.05, r * 0.15), c + Vector2(-r * 0.3, r), c + Vector2(r * 0.7, -r * 0.2), c + Vector2(r * 0.05, -r * 0.2)])
		Element.Type.WATER:
			ci.draw_circle(c, r + 1.0, outline)
			ci.draw_circle(c, r, col)
			return
		Element.Type.VOID:
			ci.draw_arc(c, r, 0.0, TAU, 16, outline, 4.0)
			ci.draw_arc(c, r, 0.0, TAU, 16, col, 2.0)
			return
		_:
			return
	ci.draw_colored_polygon(pts, col)
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, outline, 1.0)
