class_name FishingMeters
extends Control
## Draws the cast power meter and the reel tension bar + progress bar.

var fisher: FishingController


var _was_active := false


func _process(_delta: float) -> void:
	var active := fisher != null and fisher.state in [FishingController.State.CHARGING, FishingController.State.REELING]
	# Redraw while active, and once more when it ends so the bars are cleared.
	if active or _was_active:
		queue_redraw()
	_was_active = active


func _draw() -> void:
	if fisher == null:
		return
	match fisher.state:
		FishingController.State.CHARGING:
			_draw_power()
		FishingController.State.REELING:
			_draw_reel()


func _draw_power() -> void:
	var r := Rect2(190, 214, 100, 8)
	draw_rect(r.grow(1), Color("#1b1b2f"))
	draw_rect(r, Color("#3a4470"))
	var fill := Rect2(r.position, Vector2(r.size.x * fisher.power, r.size.y))
	draw_rect(fill, Color("#f5d93a").lerp(Color("#e8573a"), fisher.power))


func _draw_reel() -> void:
	var wide := 28.0 if Settings.large_bar else 16.0
	var bar := Rect2(448.0 - wide, 70, wide, 130)
	var element_color := Element.color_of(fisher.current_fish.element)
	draw_rect(bar.grow(2), Color("#1b1b2f"))
	draw_rect(bar, Color("#2b3158"))
	# Danger bands: slack at the bottom, snap at the top.
	var slack_h := bar.size.y * FishingController.SLACK_LEVEL
	var snap_h := bar.size.y * (1.0 - FishingController.SNAP_LEVEL)
	draw_rect(Rect2(bar.position.x, bar.end.y - slack_h, bar.size.x, slack_h), Color(0.3, 0.4, 0.7, 0.8))
	draw_rect(Rect2(bar.position.x, bar.position.y, bar.size.x, snap_h), Color(0.9, 0.2, 0.2, 0.8))
	# Safe zone (moves as the fish pulls).
	var zh := bar.size.y * fisher.zone_half() * 2.0
	var zy := bar.end.y - bar.size.y * fisher.zone_center - zh / 2.0
	draw_rect(Rect2(bar.position.x, zy, bar.size.x, zh), Color(element_color, 0.85))
	var icon := Art.texture("icon_element_%s" % Element.name_of(fisher.current_fish.element).to_lower())
	if icon != null:  # distinct shapes, so it also covers the colorblind cue
		draw_texture_rect(icon, Rect2(bar.position.x - 18, zy + zh / 2.0 - 7, 14, 14), false)
	elif Settings.colorblind:
		ElementShape.draw(self, fisher.current_fish.element, Vector2(bar.position.x - 9, zy + zh / 2.0), 5.5, element_color)
	if fisher.pulse_warning:  # Fire fish: heat pulse incoming
		var flash := 0.8 if Settings.no_flash else 0.5 + 0.5 * sin(Time.get_ticks_msec() / 40.0)
		draw_rect(bar.grow(3), Color("#ff8a3a", flash), false, 2.0)
	if fisher.wave_warning:  # a storm wave is about to tug the line: ease off
		var blink := 0.9 if Settings.no_flash else 0.55 + 0.45 * sin(Time.get_ticks_msec() / 60.0)
		draw_rect(bar.grow(3), Color("#bfe0ff", blink), false, 2.0)
		draw_string(ThemeDB.fallback_font, Vector2(bar.position.x - 30, bar.position.y - 20), "WAVE!",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#bfe0ff"), 2)
	# Tension marker.
	var my := bar.end.y - bar.size.y * fisher.tension
	var danger := fisher.tension >= FishingController.SNAP_LEVEL or fisher.tension <= FishingController.SLACK_LEVEL
	var mc := Color("#ff4040") if danger else Color.WHITE
	draw_rect(Rect2(bar.position.x - 4, my - 1, bar.size.x + 8, 3), mc)

	# Element matchup and status effects.
	var font := ThemeDB.fallback_font
	if fisher.matchup != 1.0:
		var strong := fisher.matchup > 1.0
		draw_string(font, Vector2(bar.position.x - 14, bar.end.y + 14), "x%.1f %s" % [fisher.matchup, "STRONG" if strong else "WEAK"],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#6cc060") if strong else Color("#e8573a"), 2)
	if fisher.reel_status != &"":
		var txt := "FROZEN!" if fisher.reel_status == &"frozen" else "REVERSED!"
		draw_string(font, Vector2(bar.position.x - 30, bar.position.y - 8), txt,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#8fe3f0") if fisher.reel_status == &"frozen" else Color("#b05cf0"), 2)

	# Progress bar.
	var pb := Rect2(454, 70, 6, 130)
	draw_rect(pb.grow(2), Color("#1b1b2f"))
	draw_rect(pb, Color("#2b3158"))
	var ph := pb.size.y * clampf(fisher.progress, 0.0, 1.0)
	draw_rect(Rect2(pb.position.x, pb.end.y - ph, pb.size.x, ph), Color("#6cc060"))
