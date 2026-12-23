class_name Forage
extends Node2D
## Something to pick up out in the wild: driftwood, shells, berries or a bottle.
## Gathered things grow back the next day.

const KINDS := {
	&"driftwood": "Gather driftwood", &"shell": "Pick up a pretty shell",
	&"berries": "Pick berries", &"bottle": "Open a drifting bottle",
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
	(today["picked"] as Array).append(id)
	Audio.play(&"coin")
	remove_from_group("interactable")
	queue_free()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var ink := Color("#1b1b2f")
	draw_circle(Vector2(0, -1), 5.0, Color(0, 0, 0, 0.18))
	match kind:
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
