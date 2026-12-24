class_name Ruin
extends Node2D
## A forgotten place out in the wild with a chest you can open once.

const NAMES: Array[String] = ["Fisher's Shrine", "Sunken Wreck", "Standing Stones"]
const COINS := 150

var region_id: StringName
var which := 0
var interact_range := 30.0
var _t := 0.0


func id() -> String:
	return "%s:%d" % [region_id, which]


func found() -> bool:
	return id() in GameState.ruins_found


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("ruin")


func prompt_text() -> String:
	return "%s (searched)" % NAMES[which] if found() else "Search the %s" % NAMES[which]


func interact(_player: Node) -> void:
	if found():
		GameState.notice.emit("Nothing left here but the wind.")
		return
	GameState.ruins_found.append(id())
	GameState.gold += COINS
	GameState.gems += 1
	Crafting.add_material([&"rope", &"pearl", &"driftwood"][which], 2)
	Progress.gain_xp(60)
	GameState.notice.emit("You discovered the %s! %d coins and a gem in an old chest." % [NAMES[which], COINS])
	Audio.play(&"coin")
	SaveSystem.request_save()


func _process(delta: float) -> void:
	_t += delta
	if Screen.sees(self):
		queue_redraw()


func _draw() -> void:
	var ink := Color("#1b1b2f")
	var stone := Color("#9a94a8")
	draw_circle(Vector2(0, -6), 26.0, Color(0, 0, 0, 0.12))
	match which:
		0:  # a shrine: two pillars, a lintel and a fish carved above
			for x: float in [-20.0, 14.0]:
				draw_rect(Rect2(x, -34, 7, 34), stone)
				draw_rect(Rect2(x, -34, 7, 34), ink, false, 1.0)
			draw_rect(Rect2(-24, -40, 49, 7), stone.lightened(0.15))
			draw_rect(Rect2(-24, -40, 49, 7), ink, false, 1.0)
			draw_colored_polygon(PackedVector2Array([Vector2(-6, -46), Vector2(2, -51), Vector2(8, -46), Vector2(2, -42)]), Color("#f5d93a"))
		1:  # the ribs and mast of an old boat
			draw_colored_polygon(PackedVector2Array([Vector2(-30, -4), Vector2(28, -8), Vector2(18, 4), Vector2(-22, 4)]), Color("#6b4423"))
			for x in range(-20, 24, 10):
				draw_line(Vector2(x, -4), Vector2(x - 3, -18), Color("#4a3426"), 2.0)
			draw_line(Vector2(0, -6), Vector2(8, -44), Color("#4a3426"), 3.0)
			draw_colored_polygon(PackedVector2Array([Vector2(8, -42), Vector2(22, -30), Vector2(6, -26)]), Color("#d8d0c0"))
		2:  # a ring of standing stones
			for i in 6:
				var p := Vector2.from_angle(TAU * i / 6.0) * Vector2(26, 14) + Vector2(0, -10)
				draw_rect(Rect2(p - Vector2(3, 14), Vector2(7, 16)), stone.darkened(0.1 if i % 2 else 0.0))
				draw_rect(Rect2(p - Vector2(3, 14), Vector2(7, 16)), ink, false, 1.0)
	# The chest.
	draw_rect(Rect2(-7, -9, 14, 9), Color("#8a5a32"))
	draw_rect(Rect2(-7, -9, 14, 9), ink, false, 1.0)
	draw_rect(Rect2(-7, -9 - (4 if found() else 0), 14, 3), Color("#c08a4a"))
	draw_rect(Rect2(-1, -6, 3, 3), Color("#f5d93a"))
	if not found() and fposmod(_t, 2.0) < 0.3:
		draw_line(Vector2(6, -14), Vector2(12, -14), Color.WHITE, 1.0)
		draw_line(Vector2(9, -17), Vector2(9, -11), Color.WHITE, 1.0)
