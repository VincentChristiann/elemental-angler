class_name Storehouse
extends Node2D
## The store at each island's central landmark. Every island opens the same one.
## Origin is the landmark's base; [F] walks in.

var interact_range := 38.0


func _ready() -> void:
	add_to_group("interactable")


func prompt_text() -> String:
	return "Enter the storehouse"


func interact(_player: Node) -> void:
	GameState.interior_requested.emit(&"storehouse", self)


func _draw() -> void:  # a small chest by the door marks the spot
	var at := Vector2(16, -9)
	draw_rect(Rect2(at, Vector2(12, 9)), Color("#1b1b2f"))
	draw_rect(Rect2(at + Vector2(1, 1), Vector2(10, 3)), Color("#c08a4a"))
	draw_rect(Rect2(at + Vector2(1, 5), Vector2(10, 3)), Color("#8a5a32"))
	draw_rect(Rect2(at + Vector2(5, 3), Vector2(2, 3)), Color("#f5d93a"))
