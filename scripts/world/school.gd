class_name School
extends Node2D
## The island school, open again once the bell rings.

var interact_range := 40.0


func _ready() -> void:
	add_to_group("interactable")


func prompt_text() -> String:
	return "Look in at the school"


func interact(_player: Node) -> void:
	StoryTalk.say([["", "Twelve voices, all getting the same sum wrong. Someone has drawn a bell on every page."]])


func _draw() -> void:
	var ink := Color("#1b1b2f")
	draw_rect(Rect2(-29, -31, 58, 32), ink)
	draw_rect(Rect2(-28, -30, 56, 30), Color("#f2e0c0"))
	var roof := PackedVector2Array([Vector2(-34, -30), Vector2(0, -52), Vector2(34, -30)])
	draw_colored_polygon(roof, Color("#c8503a"))
	draw_polyline(roof + PackedVector2Array([roof[0]]), ink, 1.0)
	draw_rect(Rect2(-6, -18, 12, 18), Color("#6b4423"))
	for x: float in [-21.0, 11.0]:
		draw_rect(Rect2(x - 1, -23, 12, 11), ink)
		draw_rect(Rect2(x, -22, 10, 9), Color("#8fe3f0"))
	draw_rect(Rect2(-1, -66, 2, 15), ink)
	draw_rect(Rect2(1, -66, 10, 7), Color("#f5d93a"))
