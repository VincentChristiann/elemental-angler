class_name Boat
extends Node2D
## Your boat, moored past the end of the dock. Only exists once you own one.
## Interact with [F] to open the travel menu. Origin is the waterline centre.

var interact_range := 44.0


func _ready() -> void:
	add_to_group("interactable")
	GameState.equipment_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	visible = GameState.boat != null
	queue_redraw()


func prompt_text() -> String:
	return "Sail somewhere"


func interact(_player: Node) -> void:
	if GameState.boat != null:
		GameState.travel_opened.emit(self)


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()  # idle bob


func _draw() -> void:
	if GameState.boat == null:
		return
	var bob := sin(Time.get_ticks_msec() / 400.0) * 1.0
	var outline := Color("#1b1b2f")
	var hull := Color("#a8743c")
	if GameState.boat.tier >= 2:  # Sloop: longer hull, mast and sail
		draw_colored_polygon(PackedVector2Array([Vector2(-20, -6 + bob), Vector2(20, -6 + bob),
				Vector2(14, 6 + bob), Vector2(-14, 6 + bob)]), Color("#8b5a2b"))
		draw_rect(Rect2(-1, -30 + bob, 2, 25), Color("#6b4423"))
		draw_colored_polygon(PackedVector2Array([Vector2(1, -30 + bob), Vector2(16, -8 + bob), Vector2(1, -8 + bob)]), Color("#f4f4f8"))
		draw_polyline(PackedVector2Array([Vector2(-20, -6 + bob), Vector2(-14, 6 + bob), Vector2(14, 6 + bob), Vector2(20, -6 + bob)]), outline, 1.0)
	else:  # Skiff
		draw_colored_polygon(PackedVector2Array([Vector2(-14, -4 + bob), Vector2(14, -4 + bob),
				Vector2(9, 5 + bob), Vector2(-9, 5 + bob)]), hull)
		draw_polyline(PackedVector2Array([Vector2(-14, -4 + bob), Vector2(-9, 5 + bob), Vector2(9, 5 + bob), Vector2(14, -4 + bob)]), outline, 1.0)
		draw_rect(Rect2(-6, -6 + bob, 12, 2), Color("#6b4423"))
