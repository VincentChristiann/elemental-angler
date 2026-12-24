class_name Forage
extends Node2D
## Something to pick up out in the wild: driftwood, shells, berries or a bottle.
## Gathered things grow back the next day.

const KINDS := {
	&"driftwood": "Gather driftwood", &"shell": "Pick up a pretty shell",
	&"berries": "Pick berries", &"bottle": "Open a drifting bottle",
	&"wreck": "Salvage the wreck", &"crate": "Haul in the crate",
}

var kind: StringName
var id := ""
var interact_range := 18.0
var _t := randf() * 6.0


static func picked(id_: String) -> bool:
	return (GameState.town_today().get("picked", []) as Array).has(id_)


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("forage")
	if kind in [&"wreck", &"crate"]:
		add_to_group("sea_find")
		interact_range = 40.0


func prompt_text() -> String:
	return KINDS[kind]


func interact(_player: Node) -> void:
	var today := GameState.town_today()
	if not today.has("picked"):
		today["picked"] = []
	match kind:
		&"driftwood":
			if Crafting.add_material(&"driftwood", 2) == 0:
				GameState.notice.emit("Your hold has no room for driftwood.")
				return
			GameState.notice.emit("+2 driftwood. Enough of it builds a house.")
		&"shell":
			var coins := 5 + randi() % 16
			GameState.gold += coins
			GameState.notice.emit("A pretty shell. You sell it on for %d coins." % coins)
		&"berries":
			GameState.energy = minf(Needs.MAX, GameState.energy + 8.0)
			GameState.notice.emit("Sweet berries. +8 energy.")
		&"bottle":
			var coins := 20 + randi() % 41
			GameState.gold += coins
			GameState.notice.emit("A note: \"%s\" ...and %d coins." % [Chatter.TIPS[randi() % Chatter.TIPS.size()], coins])
		&"wreck":
			var coins := 60 + randi() % 91
			GameState.gold += coins
			Crafting.add_material(&"driftwood", 3)
			GameState.notice.emit("You salvage the wreck: %d coins and some timber." % coins)
		&"crate":
			var coins := 15 + randi() % 26
			GameState.gold += coins
			Crafting.add_material(&"rope", 1)
			GameState.notice.emit("A lost crate: rope and %d coins." % coins)
	(today["picked"] as Array).append(id)
	Audio.play(&"coin")
	remove_from_group("interactable")
	queue_free()


func _process(delta: float) -> void:
	_t += delta
	if Screen.sees(self):
		queue_redraw()


func _draw() -> void:
	var ink := Color("#1b1b2f")
	if kind in [&"wreck", &"crate"]:
		draw_set_transform(Vector2(0, roundf(Sea.bob(position))), Sea.tilt(position))
	else:
		draw_circle(Vector2(0, -1), 5.0, Color(0, 0, 0, 0.18))
	match kind:
		&"wreck":
			draw_colored_polygon(PackedVector2Array([Vector2(-24, -6), Vector2(20, -12), Vector2(12, 2), Vector2(-16, 2)]), Color("#6b4423"))
			draw_line(Vector2(-2, -8), Vector2(8, -36), Color("#4a3426"), 3.0)
			draw_colored_polygon(PackedVector2Array([Vector2(7, -34), Vector2(20, -24), Vector2(5, -18)]), Color("#d8d0c0"))
			draw_line(Vector2(-26, 3), Vector2(22, 3), Color(1, 1, 1, 0.5), 1.0)
		&"crate":
			draw_rect(Rect2(-7, -10, 14, 12), Color("#c08a4a"))
			draw_rect(Rect2(-7, -10, 14, 12), ink, false, 1.0)
			draw_line(Vector2(-7, -10), Vector2(7, 2), Color("#6b4423"), 1.0)
			draw_line(Vector2(-10, 3), Vector2(10, 3), Color(1, 1, 1, 0.5), 1.0)
		&"driftwood":
			draw_line(Vector2(-7, -2), Vector2(6, -6), ink, 5.0)
			draw_line(Vector2(-6, -2), Vector2(5, -6), Color("#a8743c"), 3.0)
			draw_line(Vector2(-4, -7), Vector2(4, -1), Color("#8a5a32"), 2.0)
		&"shell":
			draw_circle(Vector2(0, -4), 4.0, ink)
			draw_circle(Vector2(0, -4), 3.0, Color("#ffc4d8"))
			draw_line(Vector2(0, -6), Vector2(0, -2), Color("#c06a8a"), 1.0)
		&"berries":
			draw_circle(Vector2(0, -5), 6.0, Color("#2f7a34"))
			for off: Vector2 in [Vector2(-3, -6), Vector2(2, -7), Vector2(1, -3)]:
				draw_circle(off, 1.8, Color("#e8435a"))
		&"bottle":
			draw_rect(Rect2(-3, -10, 6, 9), ink)
			draw_rect(Rect2(-2, -9, 4, 7), Color("#8fe3f0"))
			draw_rect(Rect2(-1, -13, 2, 4), Color("#8a5a32"))
	if fposmod(_t, 2.5) < 0.25:  # a glint so it can be spotted
		draw_line(Vector2(3, -12), Vector2(7, -12), Color.WHITE, 1.0)
		draw_line(Vector2(5, -14), Vector2(5, -10), Color.WHITE, 1.0)
