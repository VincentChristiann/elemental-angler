class_name FxAnim
extends RefCounted
## Motion made in code from single drawings: swimming fish and auction gestures.

const SLICE := 2  # source pixels per swimming strip


## Draws a left-facing fish with a wave running from a still head to a busy tail.
static func swim(ci: CanvasItem, tex: Texture2D, rect: Rect2, phase: float, sway := 1.6, tint := Color.WHITE) -> void:
	var w := tex.get_width()
	var h := tex.get_height()
	var k := rect.size / Vector2(w, h)
	var x := 0
	while x < w:
		var cut := mini(SLICE, w - x)
		var along := float(x) / float(w)
		var lift := sin(phase - along * 5.0) * sway * along * along
		ci.draw_texture_rect_region(tex, Rect2(rect.position + Vector2(x * k.x, lift * k.y), Vector2(cut * k.x, h * k.y)),
				Rect2(x, 0, cut, h), tint)
		x += cut


## A bidder's numbered paddle held up, its handle's foot at `hand`.
static func paddle(ci: CanvasItem, hand: Vector2, raised: float, number: int) -> void:
	if raised <= 0.0:
		return
	var top := hand + Vector2(0, -10.0 * minf(raised, 1.0))
	ci.draw_line(hand, top, Color("#8a5a32"), 2.0)
	ci.draw_circle(top + Vector2(0, -4), 6.0, Color("#1b1b2f"))
	ci.draw_circle(top + Vector2(0, -4), 5.0, Color("#f4f4f8"))
	ci.draw_string(ThemeDB.fallback_font, top + Vector2(-6, -1), str(number),
			HORIZONTAL_ALIGNMENT_CENTER, 12, 8, Color("#1b1b2f"))


## A gavel tapping at `grip`: it lifts slowly, then strikes. `beat` counts taps.
static func gavel(ci: CanvasItem, grip: Vector2, beat: float) -> void:
	var p := fposmod(beat, 1.0)
	var lift := p / 0.8 if p < 0.8 else 1.0 - (p - 0.8) / 0.2
	var head := grip + Vector2(5, -2).rotated(-1.3 * lift) * 1.6
	ci.draw_line(grip, head, Color("#8a5a32"), 2.0)
	ci.draw_rect(Rect2(head - Vector2(3, 3), Vector2(6, 6)), Color("#1b1b2f"))
	ci.draw_rect(Rect2(head - Vector2(2, 2), Vector2(4, 4)), Color("#c08a4a"))
	if p > 0.95 or p < 0.08:  # the knock
		for d: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(0, -1.4)]:
			ci.draw_line(head + d * 5.0, head + d * 8.0, Color("#f5d93a"), 1.0)
